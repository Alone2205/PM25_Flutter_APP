// lib/screens/notifications_screen.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../service/notification_store.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _loading = true;
  List<StoredNotification> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    _items = await NotificationStore.getAll();
    setState(() => _loading = false);
  }

  Future<void> _clearAll() async {
    await NotificationStore.clear();
    await _load();
  }

  // ปุ่มทดสอบ เพิ่มรายการจำลอง
  Future<void> _addFake() async {
    await NotificationStore.add(
      'ทดสอบแจ้งเตือน',
      'นี่คือรายการทดสอบที่บันทึกลงประวัติ',
      data: {'debug': 'true'},
    );
    await _load();
  }

  String _fmt(DateTime dt) =>
      DateFormat('d MMM yyyy HH:mm', 'th_TH').format(dt);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('การแจ้งเตือน'),
        actions: [
          IconButton(
            tooltip: 'เพิ่มทดสอบ',
            onPressed: _addFake,
            icon: const Icon(Icons.add_alert),
          ),
          IconButton(
            tooltip: 'ลบทั้งหมด',
            onPressed: _items.isEmpty ? null : _clearAll,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? _empty()
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: _items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final n = _items[i];
                      return Material(
                        color: Colors.white,
                        elevation: 1,
                        borderRadius: BorderRadius.circular(12),
                        child: ListTile(
                          title: Text(n.title.isEmpty ? '(ไม่มีหัวข้อ)' : n.title,
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (n.body.isNotEmpty) Text(n.body),
                              const SizedBox(height: 4),
                              Text(_fmt(n.time),
                                  style: const TextStyle(
                                      color: Colors.black54, fontSize: 12)),
                            ],
                          ),
                          onTap: () {
                            // ถ้าต้องการดีพ์ลิงก์ไปหน้าเฉพาะ ให้เช็ค n.data ที่นี่
                          },
                        ),
                      );
                    },
                  ),
                ),
    );
  }

  Widget _empty() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            Icon(Icons.notifications_none, size: 64, color: Colors.black26),
            SizedBox(height: 12),
            Text('ยังไม่มีประวัติการแจ้งเตือน',
                style: TextStyle(fontWeight: FontWeight.w700)),
            SizedBox(height: 6),
            Text(
              'เมื่อมีแจ้งเตือนใหม่ (หรือกดทดสอบบนมุมขวา) เราจะเก็บไว้ที่นี่ให้ดูย้อนหลังได้',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }
}
