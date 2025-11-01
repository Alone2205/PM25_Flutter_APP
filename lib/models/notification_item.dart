// lib/models/notification_item.dart
class NotificationItem {
  final String id;
  final String title;
  final String body;

  final String province;
  final String pm25Now;
  final String aqiNow;
  final String pm25Pred1d;
  final String stationId;
  final String obsTime;

  final DateTime receivedAt;

  NotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.province,
    required this.pm25Now,
    required this.aqiNow,
    required this.pm25Pred1d,
    required this.stationId,
    required this.obsTime,
    required this.receivedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'province': province,
        'pm25Now': pm25Now,
        'aqiNow': aqiNow,
        'pm25Pred1d': pm25Pred1d,
        'stationId': stationId,
        'obsTime': obsTime,
        'receivedAt': receivedAt.toIso8601String(),
      };

  factory NotificationItem.fromJson(Map<String, dynamic> j) => NotificationItem(
        id: j['id'] as String,
        title: j['title'] as String,
        body: j['body'] as String,
        province: j['province'] as String? ?? '',
        pm25Now: j['pm25Now'] as String? ?? '',
        aqiNow: j['aqiNow'] as String? ?? '',
        pm25Pred1d: j['pm25Pred1d'] as String? ?? '',
        stationId: j['stationId'] as String? ?? '',
        obsTime: j['obsTime'] as String? ?? '',
        receivedAt: DateTime.tryParse(j['receivedAt'] as String? ?? '') ?? DateTime.now(),
      );
}
