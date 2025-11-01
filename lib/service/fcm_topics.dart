// lib/service/fcm_topic.dart
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// ช่วยจัดการ topic สำหรับจังหวัด (encode ชื่อจังหวัดภาษาไทยให้ปลอดภัย)
class FcmTopics {
  /// แปลงชื่อจังหวัด → topic ที่ใช้กับ FCM (เช่น "กรุงเทพมหานคร" → area-%E0%B8%81%E0%... )
  static String normalizeProvince(String provinceTH) {
    final cleaned = provinceTH.trim();
    final encoded = Uri.encodeComponent(cleaned); // สำคัญมาก: encode ภาษาไทย
    return 'area-$encoded';
  }

  /// สมัครรับ topic ของจังหวัดนั้น ๆ
  static Future<void> subscribeToProvinceTopic(String provinceTH) async {
    if (provinceTH.isEmpty || provinceTH == '-1') return;
    final topic = normalizeProvince(provinceTH);
    await FirebaseMessaging.instance.subscribeToTopic(topic);
    debugPrint('✅ Subscribed to topic: $topic');
  }

  /// ยกเลิกรับ topic ของจังหวัด
  static Future<void> unsubscribeFromProvinceTopic(String provinceTH) async {
    if (provinceTH.isEmpty || provinceTH == '-1') return;
    final topic = normalizeProvince(provinceTH);
    await FirebaseMessaging.instance.unsubscribeFromTopic(topic);
    debugPrint('🚫 Unsubscribed from topic: $topic');
  }

  /// (ออปชัน) สมัครรับ topic รวมทั้งประเทศ
  static Future<void> subscribeAll() async {
    await FirebaseMessaging.instance.subscribeToTopic('area-all');
    debugPrint('✅ Subscribed to topic: area-all');
  }

  /// (ออปชัน) ยกเลิก topic รวมทั้งประเทศ
  static Future<void> unsubscribeAll() async {
    await FirebaseMessaging.instance.unsubscribeFromTopic('area-all');
    debugPrint('🚫 Unsubscribed from topic: area-all');
  }
}
