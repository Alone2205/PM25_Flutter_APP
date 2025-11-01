// lib/utils/client_id_manager.dart
import 'package:shared_preferences/shared_preferences.dart';

/// ✅ ClientIdManager — จัดการ client_id ของผู้ใช้ภายในเครื่อง
/// - ยิง API /api/add_client ตอนเปิดแอปเท่านั้น (จาก main.dart)
/// - หน้านี้ "ไม่ยิง API เอง" อีกเลย
/// - ใช้เพียงดึงค่า client_id ที่เคยบันทึกไว้ใน SharedPreferences
class ClientIdManager {
  static const String _keyClientId = 'client_id';

  /// ✅ ดึง client_id ที่เคยบันทึกไว้
  /// ถ้ามีอยู่แล้ว → คืนค่าเดิม
  /// ถ้ายังไม่มี → สร้าง fallback (timestamp) ชั่วคราว แต่ไม่ยิง API ใหม่
  static Future<String> getClientId() async {
    final prefs = await SharedPreferences.getInstance();
    final savedId = prefs.getString(_keyClientId);

    if (savedId != null && savedId.isNotEmpty) {
      // คืนค่า client_id เดิมที่เคยบันทึกไว้
      return savedId;
    }

    // 🔸 fallback กรณียังไม่มี client_id (แต่จะไม่ยิง API ใหม่)
    final fallback = DateTime.now().millisecondsSinceEpoch.toString();
    await prefs.setString(_keyClientId, fallback);
    return fallback;
  }

  /// ✅ บันทึก client_id ใหม่ (เรียกใช้หลังจาก API /api/add_client สำเร็จใน main.dart)
  static Future<void> saveClientId(String clientId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyClientId, clientId);
  }
}
