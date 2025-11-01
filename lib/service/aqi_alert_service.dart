// lib/service/aqi_alert_service.dart
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:firebase_messaging/firebase_messaging.dart';
import '../constants/strings.dart';

class AqiAlertService {
  static final _debouncer = _Debouncer(const Duration(seconds: 20));

  static Future<void> check({
    required String clientId,
    required double lat,
    required double lng,
    required int aqi,
    double? pm25,
    double? pm10,
    double? temperature,
    double? humidity,
    double? rainfall,
    DateTime? measuredAt,
    void Function(String title, String message)? onLocalNotify,
  }) async {
    _debouncer.run(() async {
      final uri = Uri.parse(AppStrings.apiAqiCheck);
      final fcmToken = await FirebaseMessaging.instance.getToken();

      final body = {
        'clientId': clientId,
        'lat': lat,
        'lng': lng,
        'aqi': aqi,
        'pm25': pm25,
        'pm10': pm10,
        'temperature': temperature,
        'humidity': humidity,
        'rainfall': rainfall,
        'measuredAt': (measuredAt ?? DateTime.now().toUtc()).toIso8601String(),
        if (fcmToken != null && fcmToken.isNotEmpty) 'fcmToken': fcmToken,
      };

      try {
        final resp = await http.post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        );

        if (resp.statusCode == 200) {
          final json = jsonDecode(resp.body);
          final fired = json['alertFired'] == true || json['alert'] != null;
          if (fired && json['alert'] != null && onLocalNotify != null) {
            final title = (json['alert']['title'] ?? 'AQI Alert').toString();
            final msg   = (json['alert']['message'] ?? '').toString();
            onLocalNotify(title, msg);
          }
        }
      } catch (_) {/* ignore */}
    });
  }
}

class _Debouncer {
  _Debouncer(this.delay);
  final Duration delay;
  Timer? _t;
  void run(FutureOr<void> Function() action) {
    _t?.cancel();
    _t = Timer(delay, () => action());
  }
}
