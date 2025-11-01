// lib/screens/graph_screen.dart
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:fl_chart/fl_chart.dart';

import '../constants/strings.dart';

class GraphScreen extends StatefulWidget {
  const GraphScreen({super.key});

  @override
  State<GraphScreen> createState() => _GraphScreenState();
}

class _GraphScreenState extends State<GraphScreen> {
  late Future<List<_ProvincePm>> _future;
  int _touchedIndex = -1;

  @override
  void initState() {
    super.initState();
    _future = _fetchTopProvinces(limit: 10);
  }

  // ======= Service (อยู่ไฟล์นี้เลย) =======
  Future<List<_ProvincePm>> _fetchTopProvinces({int limit = 10}) async {
    final uri = Uri.parse('${AppStrings.apiGetTopPm25}?limit=$limit');
    final res = await http.get(uri);
    if (res.statusCode != 200) {
      throw Exception('โหลดข้อมูลไม่สำเร็จ: ${res.statusCode} ${res.body}');
    }
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final list = (body['data'] as List).cast<Map<String, dynamic>>();
    return list
        .map((e) => _ProvincePm(
              province: e['province']?.toString() ?? '-',
              weatherId: e['weatherId']?.toString() ?? '-',
              pm25: (e['pm25'] as num?)?.toDouble() ?? 0.0,
            ))
        .toList();
  }

  // ======= Utils =======
  Color _colorFor(double pm) {
    if (pm >= 75) return const Color(0xFFE53935); // แดงเข้ม
    if (pm >= 50) return const Color(0xFFFF8F00); // ส้ม
    if (pm >= 25) return const Color(0xFFFFD600); // เหลือง
    if (pm >= 15) return const Color(0xFF7CB342); // เขียว
    return const Color(0xFF29B6F6); // ฟ้า
  }

  String _levelText(double pm) {
    if (pm >= 75) return 'อันตรายมาก';
    if (pm >= 50) return 'อันตราย';
    if (pm >= 25) return 'ปานกลาง';
    if (pm >= 15) return 'ดี';
    return 'ดีเยี่ยม';
  }

  // ⬅️ ฟังก์ชันที่หายไป: วาด legend จุดกลม + ป้ายข้อความ
  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }

  // ======= UI =======
  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.of(context).size.width < 360 ? 10.0 : 14.0;

    return Scaffold(
      appBar: AppBar(title: const Text('Top 10 PM2.5 (แนวนอน)')),
      body: Padding(
        padding: EdgeInsets.all(pad),
        child: FutureBuilder<List<_ProvincePm>>(
          future: _future,
          builder: (context, s) {
            if (s.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (s.hasError) {
              return Center(child: Text('เกิดข้อผิดพลาด: ${s.error}'));
            }
            final data = (s.data ?? []).toList();
            if (data.isEmpty) {
              return const Center(child: Text('ไม่พบข้อมูล'));
            }

            // เรียงจากมากไปน้อย
            data.sort((a, b) => b.pm25.compareTo(a.pm25));

            final maxVal =
                data.map((e) => e.pm25).reduce((a, b) => a > b ? a : b);
            final maxY = (maxVal == 0 ? 100 : maxVal) * 1.15;

            final groups = <BarChartGroupData>[
              for (int i = 0; i < data.length; i++)
                BarChartGroupData(
                  x: i,
                  barRods: [
                    BarChartRodData(
                      toY: data[i].pm25,
                      width: 18,
                      gradient: LinearGradient(
                        colors: [
                          _colorFor(data[i].pm25).withOpacity(0.95),
                          _colorFor(data[i].pm25).withOpacity(0.75),
                        ],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ],
                  showingTooltipIndicators: const [0],
                )
            ];

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Row(
                  children: [
                    const Icon(Icons.leaderboard, color: Color(0xFFD85E5E)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Top ${data.length} จังหวัดที่ค่า PM2.5 สูงสุด',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'หน่วย: µg/m³  •  แตะแท่งเพื่อดูรายละเอียด',
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
                const SizedBox(height: 10),

                // Legend (ใช้ _legendDot ที่เพิ่มมา)
                Wrap(
                  spacing: 16,
                  runSpacing: 6,
                  children: [
                    _legendDot(_colorFor(5), 'ดีเยี่ยม'),
                    _legendDot(_colorFor(16), 'ดี'),
                    _legendDot(_colorFor(30), 'ปานกลาง'),
                    _legendDot(_colorFor(55), 'อันตราย'),
                    _legendDot(_colorFor(80), 'อันตรายมาก'),
                  ],
                ),

                const SizedBox(height: 12),

                // สรุปสั้น ๆ ช่วยอ่านชื่อยาว
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: const [
                          Expanded(
                              child: Text('จังหวัด',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12))),
                          SizedBox(width: 8),
                          Text('PM2.5',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 12)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ...data.take(6).map((e) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    e.province,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(e.pm25.toStringAsFixed(1),
                                    style: const TextStyle(fontSize: 12)),
                              ],
                            ),
                          )),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // กราฟ Horizontal (หมุนกราฟ)
                Expanded(
                  child: RotatedBox(
                    quarterTurns: 1,
                    child: BarChart(
                      BarChartData(
                        maxY: maxY,
                        barGroups: groups,
                        borderData: FlBorderData(show: false),
                        gridData: FlGridData(
                          show: true,
                          drawHorizontalLine: true,
                          horizontalInterval: maxY / 5,
                          getDrawingHorizontalLine: (v) => FlLine(
                            color: Colors.grey.shade300,
                            strokeWidth: 1,
                          ),
                          drawVerticalLine: false,
                        ),
                        barTouchData: BarTouchData(
                          enabled: true,
                          handleBuiltInTouches: true,
                          touchCallback: (evt, resp) {
                            setState(() {
                              _touchedIndex =
                                  resp?.spot?.touchedBarGroupIndex ?? -1;
                            });
                          },
                          touchTooltipData: BarTouchTooltipData(
                            tooltipRoundedRadius: 10,
                            tooltipPadding: const EdgeInsets.all(8),
                            getTooltipItem: (group, gi, rod, ri) {
                              final e = data[group.x.toInt()];
                              return BarTooltipItem(
                                '${e.province}\n',
                                const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14),
                                children: [
                                  TextSpan(
                                    text:
                                        'PM2.5: ${e.pm25.toStringAsFixed(1)} µg/m³\n',
                                    style: const TextStyle(
                                        color: Colors.white70, fontSize: 12),
                                  ),
                                  TextSpan(
                                    text: 'ระดับ: ${_levelText(e.pm25)}\n',
                                    style: const TextStyle(
                                        color: Colors.white70, fontSize: 12),
                                  ),
                                  TextSpan(
                                    text: 'Weather_ID: ${e.weatherId}',
                                    style: const TextStyle(
                                        color: Colors.white70, fontSize: 12),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                        titlesData: FlTitlesData(
                          rightTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false)),
                          topTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false)),
                          // แกนซ้ายหลังหมุน = ค่า PM
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 42,
                              interval: maxY / 5,
                              getTitlesWidget: (value, meta) =>
                                  Transform.rotate(
                                angle: -math.pi / 2,
                                child: Text(value.toStringAsFixed(0),
                                    style: const TextStyle(fontSize: 11)),
                              ),
                            ),
                          ),
                          // แกนล่างหลังหมุน = ชื่อจังหวัด
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 74,
                              getTitlesWidget: (v, meta) {
                                final i = v.toInt();
                                if (i < 0 || i >= data.length) {
                                  return const SizedBox.shrink();
                                }
                                final isTouched = i == _touchedIndex;
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Transform.rotate(
                                    angle: -math.pi / 2,
                                    child: AnimatedDefaultTextStyle(
                                      duration:
                                          const Duration(milliseconds: 150),
                                      style: TextStyle(
                                        fontSize: isTouched ? 13 : 11,
                                        fontWeight: isTouched
                                            ? FontWeight.w600
                                            : FontWeight.w400,
                                        color: isTouched
                                            ? Colors.black
                                            : Colors.grey[800],
                                      ),
                                      child: SizedBox(
                                        width:
                                            130, // กว้างพอสำหรับมือถือแนวตั้ง
                                        child: Text(
                                          data[i].province,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.right,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                      swapAnimationDuration:
                          const Duration(milliseconds: 400),
                      swapAnimationCurve: Curves.easeInOut,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text('อัปเดตล่าสุด: ข้อมูลจาก API',
                      style:
                          TextStyle(fontSize: 11, color: Colors.grey[600])),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

// ======= Model (ใช้เฉพาะไฟล์นี้) =======
class _ProvincePm {
  final String province;
  final String weatherId;
  final double pm25;
  _ProvincePm(
      {required this.province,
      required this.weatherId,
      required this.pm25});
}
