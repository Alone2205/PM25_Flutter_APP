// lib/service/aqi_notifier.dart
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../constants/strings.dart';
import '../main.dart' show localNotifications, kHighChannel;

class AqiNotifier {
  /// ยิง API เซิร์ฟเวอร์ -> ตัดสินใจแจ้งเตือนฝั่งเครื่อง
  static Future<void> checkAqiAndNotify({
    required int aqi,
    double? pm25,
    double? lat,
    double? lng,
    bool force = false,
  }) async {
    try {
      final uri = Uri.parse(AppStrings.apiAqiNotify); // /api/notify/aqi
      final resp = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'userId': 'mobile', // หรือส่ง clientId ก็ได้ ถ้าคุณมี
              'aqi': aqi,
              'pm25': pm25,
              'lat': lat,
              'lng': lng,
              'force': force, // ใส่ true เพื่อทดสอบ bypass cooldown/threshold ชั่วคราว
            }),
          )
          .timeout(const Duration(seconds: 10));

      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        debugPrint('⚠️ /api/notify/aqi -> ${resp.statusCode} ${resp.body}');
        return;
      }

      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final should = data['shouldNotify'] == true;

      if (should) {
        final title = (data['title'] as String?) ?? 'แจ้งเตือนคุณภาพอากาศ';
        final body  = (data['message'] as String?) ?? 'AQI เกินเกณฑ์ที่กำหนด';
        await localNotifications.show(
          DateTime.now().millisecondsSinceEpoch ~/ 1000,
          title,
          body,
          NotificationDetails(
            android: AndroidNotificationDetails(
              kHighChannel.id,
              kHighChannel.name,
              channelDescription: kHighChannel.description,
              importance: Importance.high,
              priority: Priority.high,
              icon: '@mipmap/ic_launcher',
            ),
            iOS: const DarwinNotificationDetails(),
          ),
          payload: jsonEncode(data), // เผื่อ deep link ทีหลัง
        );
      } else {
        debugPrint('ℹ️ no notify: ${data['policy'] ?? ''}');
      }
    } catch (e) {
      debugPrint('⚠️ checkAqiAndNotify error: $e');
    }
  }

  /// helper เรียกง่าย ๆ จากหน้า UI
  static Future<void> evaluateAqiForUser({
    required int aqi,
    double? pm25,
    double? lat,
    double? lng,
    bool force = false,
  }) async {
    await checkAqiAndNotify(aqi: aqi, pm25: pm25, lat: lat, lng: lng, force: force);
  }
}
