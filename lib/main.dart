// lib/main.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ===== Screens =====
import 'screens/home_screen.dart';
import 'screens/map_screen.dart';
import 'screens/advice_screen.dart';
import 'screens/graph_screen.dart';
import 'boarding_screen.dart';
import 'screens/chatbot_screen.dart';
import 'utils/client_id_manager.dart';

// ===== Firebase / FCM / Local Notifications =====
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

// ===== FCM Topics helper =====
import 'service/fcm_topics.dart';

// ใช้ URL/endpoint จากไฟล์นี้
import 'constants/strings.dart';

// ✅ ใช้จาก aqi_notifier
import 'service/aqi_notifier.dart';

// ===================== Local notifications: public refs =====================
final FlutterLocalNotificationsPlugin localNotifications =
    FlutterLocalNotificationsPlugin();

/// Android channel (ต้องตรงกับ channel_id ที่ฝั่งเซิร์ฟเวอร์ใช้ส่ง)
const AndroidNotificationChannel kHighChannel = AndroidNotificationChannel(
  'high_importance_channel',
  'High Importance Notifications',
  description: 'Used for important notifications.',
  importance: Importance.high,
);

// ===================== Register throttle keys & flags =====================
const String _kRegLastAt = 'reg_client_last_at';
const String _kRegLastToken = 'reg_client_last_token';
const String _kRegLastClientId = 'reg_client_last_client_id';
const Duration _kRegMinInterval = Duration(hours: 24);
bool _regPosting = false; // กัน POST ซ้อนในรันเดียว

Future<bool> _shouldRegisterClient(String clientId, String? token) async {
  final prefs = await SharedPreferences.getInstance();
  final lastAtMs = prefs.getInt(_kRegLastAt);
  final lastToken = prefs.getString(_kRegLastToken);
  final lastClientId = prefs.getString(_kRegLastClientId);

  if ((token ?? '').isNotEmpty && token != lastToken) return true; // token เปลี่ยน
  if (clientId != (lastClientId ?? '')) return true;               // clientId เปลี่ยน
  if (lastAtMs == null) return true;                               // ยังไม่เคยส่ง

  final lastAt = DateTime.fromMillisecondsSinceEpoch(lastAtMs);
  if (DateTime.now().difference(lastAt) >= _kRegMinInterval) return true; // ครบกำหนด
  return false;
}

Future<void> _markRegistered(String clientId, String? token) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setInt(_kRegLastAt, DateTime.now().millisecondsSinceEpoch);
  await prefs.setString(_kRegLastToken, token ?? '');
  await prefs.setString(_kRegLastClientId, clientId);
}

// ===================== Background FCM handler =====================
@pragma('vm:entry-point')
Future<void> _firebaseBgHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  // 1) ติดตั้ง background handler ก่อน
  FirebaseMessaging.onBackgroundMessage(_firebaseBgHandler);

  // 2) Init Firebase ก่อน runApp
  await Firebase.initializeApp();

  // 3) เตรียม Local notifications + สร้างช่องบน Android
  await localNotifications.initialize(
    const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    ),
  );
  await localNotifications
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(kHighChannel);

  // 4) ขอสิทธิแจ้งเตือน
  final settings = await FirebaseMessaging.instance.requestPermission(
    alert: true,
    badge: true,
    sound: true,
  );
  debugPrint('🔔 Notification permission: ${settings.authorizationStatus}');

  // 5) ตั้งค่า FCM + ลงทะเบียน Client/Token
  await _setupFcm();

  // 6) เตรียมค่าที่ต้องใช้ตอนเปิดแอป
  final showBoarding = await _shouldShowBoarding();
  final clientId = await ClientIdManager.getClientId();

  // 7) Run the app
  runApp(MyApp(showBoarding: showBoarding, clientId: clientId));
}

/// รวมการตั้งค่า FCM + listeners
Future<void> _setupFcm() async {
  await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
    alert: true,
    badge: true,
    sound: true,
  );

  await FirebaseMessaging.instance.setAutoInitEnabled(true);

  // สมัคร topic กลาง (ถ้ามีใช้งาน)
  await FcmTopics.subscribeAll();

  // พยายามดึง Token
  String? token = await FirebaseMessaging.instance.getToken();
  if (token == null) {
    await Future.delayed(const Duration(seconds: 2));
    token = await FirebaseMessaging.instance.getToken();
  }
  debugPrint('🔑 FCM token: $token');

  // ========== ลงทะเบียน client+token (ใช้ throttle + ไม่ early return) ==========
  try {
    final clientId = await ClientIdManager.getClientId();
    if (await _shouldRegisterClient(clientId, token)) {
      if (!_regPosting) {
        _regPosting = true;
        try {
          final uri = Uri.parse(AppStrings.apiAddClient);
          final payload = <String, dynamic>{
            'Client_ID': clientId,
            'FCM_Token': token ?? '',
            'Platform': Platform.operatingSystem,
          };

          final res = await http
              .post(
                uri,
                headers: {'Content-Type': 'application/json'},
                body: jsonEncode(payload),
              )
              .timeout(const Duration(seconds: 10));

          if (res.statusCode >= 200 && res.statusCode < 300) {
            await _markRegistered(clientId, token);
            await ClientIdManager.saveClientId(clientId);
            debugPrint('✅ register Client_ID OK: ${res.statusCode}');
          } else {
            debugPrint(
                '⚠️ register Client_ID non-2xx: ${res.statusCode} body=${res.body}');
          }
        } finally {
          _regPosting = false;
        }
      }
    } else {
      debugPrint('ℹ️ skip register Client_ID (throttled / unchanged)');
    }
  } catch (e) {
    debugPrint('⚠️ register Client_ID error: $e');
  }
  // ====================================================================

  // ========== token refresh ==========
  FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
    debugPrint('🔄 FCM token refreshed');
    try {
      final clientId = await ClientIdManager.getClientId();
      if (await _shouldRegisterClient(clientId, newToken)) {
        if (!_regPosting) {
          _regPosting = true;
          try {
            final uri = Uri.parse(AppStrings.apiAddClient);
            final payload = <String, dynamic>{
              'Client_ID': clientId,
              'FCM_Token': newToken ?? '',
              'Platform': Platform.operatingSystem,
            };
            final res = await http.post(
              uri,
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode(payload),
            );
            if (res.statusCode >= 200 && res.statusCode < 300) {
              await _markRegistered(clientId, newToken);
              await ClientIdManager.saveClientId(clientId);
              debugPrint('✅ register after token refresh OK');
            } else {
              debugPrint(
                  '⚠️ register after token refresh non-2xx: ${res.statusCode}');
            }
          } finally {
            _regPosting = false;
          }
        }
      } else {
        debugPrint('ℹ️ skip refresh-register (throttled / unchanged)');
      }
    } catch (e) {
      debugPrint('⚠️ refresh-register error: $e');
    }
  });
  // ====================================================================

  // ขณะเปิดแอป (foreground)
  FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
    final n = message.notification;
    debugPrint('💬 onMessage: title=${n?.title} body=${n?.body} data=${message.data}');
    if (n != null) {
      await localNotifications.show(
        n.hashCode,
        n.title,
        n.body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            kHighChannel.id,
            kHighChannel.name,
            channelDescription: kHighChannel.description,
            icon: '@mipmap/ic_launcher',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        payload: jsonEncode(message.data),
      );
    }
  });

  // เมื่อผู้ใช้แตะ notification เพื่อเปิดแอป
  FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
    debugPrint('🔔 onMessageOpenedApp: ${message.data}');
    _handleDeepLink(message.data);
  });

  // กรณีเปิดแอปจากสถานะปิดด้วย notification
  final initial = await FirebaseMessaging.instance.getInitialMessage();
  if (initial != null) {
    debugPrint('🚀 getInitialMessage: ${initial.data}');
    _handleDeepLink(initial.data);
  }
}

void _handleDeepLink(Map<String, dynamic> data) {
  final route = data['route'] as String?;
  if (route == null) return;
  debugPrint('➡️ navigate to: $route (hook navigator here)');
}

Future<bool> _shouldShowBoarding() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getBool('boarding_completed') ?? true;
}

class MyApp extends StatelessWidget {
  final bool showBoarding;
  final String clientId;

  const MyApp({super.key, required this.showBoarding, required this.clientId});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: Colors.blueAccent,
        scaffoldBackgroundColor: Colors.grey[100],
        bottomNavigationBarTheme: const BottomNavigationBarThemeData(
          backgroundColor: Colors.white,
          selectedItemColor: Colors.blueAccent,
          unselectedItemColor: Colors.grey,
          showSelectedLabels: false,
          showUnselectedLabels: false,
          type: BottomNavigationBarType.fixed,
        ),
        useMaterial3: false,
      ),
      home: showBoarding ? const BoardingScreen() : const MainScreen(),
      routes: {
        '/chatbot': (context) => ChatBotPage(clientId: clientId),
      },
    );
  }
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});
  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _selectedIndex = 0;

  final List<Widget> _pages = const [
    HomeScreen(backgroundColor: Color(0xFFFB8383)),
    MapScreen(),
    AdviceScreen(),
    GraphScreen(),
  ];

  void _onItemTapped(int index) => setState(() => _selectedIndex = index);

  Future<void> _openChatbot() async {
    HapticFeedback.selectionClick();
    final clientId = await ClientIdManager.getClientId();
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ChatBotPage(clientId: clientId)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: _pages),
      floatingActionButton: FloatingActionButton(
        onPressed: _openChatbot,
        tooltip: 'คุยกับผู้ช่วยสุขภาพ',
        child: const Icon(Icons.local_hospital),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        selectedItemColor: const Color(0xFFD85E5E),
        unselectedItemColor: const Color(0xFF9E9E9E),
        onTap: _onItemTapped,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.location_on_outlined), label: ''),
          BottomNavigationBarItem(icon: Icon(Icons.south_america), label: ''),
          BottomNavigationBarItem(icon: Icon(Icons.favorite), label: ''),
          BottomNavigationBarItem(icon: Icon(Icons.auto_graph), label: ''),
        ],
      ),
    );
  }
}
