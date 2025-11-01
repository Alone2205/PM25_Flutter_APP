import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../services/pm_service.dart';

/// วิดเจ็ตกราฟแท่งแนวนอน Top PM2.5
/// - ดึงข้อมูลจาก PmService ตาม limit
/// - แสดง tooltip พร้อม Weather_ID
class TopPmChart extends StatefulWidget {
  final PmService service;
  final int limit;

  const TopPmChart({
    super.key,
    required this.service,
    this.limit = 10,
  });

  @override
  State<TopPmChart> createState() => _TopPmChartState();
}

class _TopPmChartState extends State<TopPmChart> {
  late Future<List<ProvincePm>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.service.fetchTop(limit: widget.limit);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<ProvincePm>>(
      future: _future,
      builder: (context, s) {
        if (s.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (s.hasError) {
          return Center(child: Text('เกิดข้อผิดพลาด: ${s.error}'));
        }
        final data = s.data ?? [];
        if (data.isEmpty) {
          return const Center(child: Text('ไม่พบข้อมูล'));
        }

        // เรียงจากมากไปน้อยเพื่ออ่านง่าย
        data.sort((a, b) => b.pm25.compareTo(a.pm25));

        final maxVal = data.map((e) => e.pm25).reduce((a, b) => a > b ? a : b);
        final maxY = (maxVal == 0 ? 100 : maxVal) * 1.
