// lib/screens/graph_screen.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:fl_chart/fl_chart.dart';

import '../constants/strings.dart';

/* ===================== Helpers ===================== */
// รองรับค่าที่ API ส่งมาเป็น number หรือ string
double _toDouble(dynamic v, {double def = 0}) {
  if (v == null) return def;
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? def;
  return def;
}

double? _toDoubleOrNull(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v);
  return null;
}

class GraphScreen extends StatefulWidget {
  const GraphScreen({super.key});
  @override
  State<GraphScreen> createState() => _GraphScreenState();
}

/* ===================== MODELS ===================== */
class _ProvincePm {
  final String province;
  final String weatherId;
  final double pm25;
  _ProvincePm({required this.province, required this.weatherId, required this.pm25});
}

class _TsPoint {
  final DateTime ts;
  final double? pm25, pm10, temperature, humidity, rainfall, windSpeed, indexCar;
  _TsPoint({
    required this.ts,
    this.pm25,
    this.pm10,
    this.temperature,
    this.humidity,
    this.rainfall,
    this.windSpeed,
    this.indexCar,
  });
  factory _TsPoint.fromJson(Map<String, dynamic> j) => _TsPoint(
        ts: DateTime.parse(j['ts']),
        pm25: _toDoubleOrNull(j['pm25']),
        pm10: _toDoubleOrNull(j['pm10']),
        temperature: _toDoubleOrNull(j['temperature']),
        humidity: _toDoubleOrNull(j['humidity']),
        rainfall: _toDoubleOrNull(j['rainfall']),
        windSpeed: _toDoubleOrNull(j['wind_speed']),
        indexCar: _toDoubleOrNull(j['index_car']),
      );
}

/// ใช้กับการพยากรณ์ 7 วัน (ค่าต่อวัน)
class _ForecastPoint {
  final DateTime day;
  final double value;
  _ForecastPoint(this.day, this.value);
}

/// ข้อมูลเฉลี่ยรายวันจาก /api/dashboard/daily/app
class _DailyAgg {
  final DateTime day;
  final double pm25;
  final double pm10;
  final double temp;
  final double humid;
  final double rain;
  final double wind;
  final double indexCar;
  final double? aqi;

  _DailyAgg({
    required this.day,
    required this.pm25,
    required this.pm10,
    required this.temp,
    required this.humid,
    required this.rain,
    required this.wind,
    required this.indexCar,
    this.aqi,
  });

  factory _DailyAgg.fromJson(Map<String, dynamic> j) => _DailyAgg(
        day: DateTime.parse(j['date']), // 'YYYY-MM-DD'
        pm25: _toDouble(j['avg_pm25']),
        pm10: _toDouble(j['avg_pm10']),
        temp: _toDouble(j['avg_temp']),
        humid: _toDouble(j['avg_humid']),
        rain: _toDouble(j['avg_rain']),
        wind: _toDouble(j['avg_wind']),
        indexCar: _toDouble(j['avg_index_car']),
        aqi: _toDoubleOrNull(j['avg_aqi']),
      );
}

/* ============== Province name -> ID (77 จังหวัด) ============== */
const Map<String, int> _provinceNameToId = {
  'กรุงเทพมหานคร': 1, 'กระบี่': 2, 'กาญจนบุรี': 3, 'กาฬสินธุ์': 4, 'กำแพงเพชร': 5,
  'ขอนแก่น': 6, 'จันทบุรี': 7, 'ฉะเชิงเทรา': 8, 'ชลบุรี': 9, 'ชัยนาท': 10,
  'ชัยภูมิ': 11, 'ชุมพร': 12, 'เชียงใหม่': 13, 'เชียงราย': 14, 'ตรัง': 15,
  'ตราด': 16, 'ตาก': 17, 'นครนายก': 18, 'นครปฐม': 19, 'นครพนม': 20,
  'นครราชสีมา': 21, 'นครศรีธรรมราช': 22, 'นครสวรรค์': 23, 'นนทบุรี': 24, 'นราธิวาส': 25,
  'น่าน': 26, 'บึงกาฬ': 27, 'บุรีรัมย์': 28, 'ปทุมธานี': 29, 'ประจวบคีรีขันธ์': 30,
  'ปราจีนบุรี': 31, 'ปัตตานี': 32, 'พระนครศรีอยุธยา': 33, 'พะเยา': 34, 'พังงา': 35,
  'พัทลุง': 36, 'พิจิตร': 37, 'พิษณุโลก': 38, 'เพชรบุรี': 39, 'เพชรบูรณ์': 40,
  'แพร่': 41, 'ภูเก็ต': 42, 'มหาสารคาม': 43, 'มุกดาหาร': 44, 'แม่ฮ่องสอน': 45,
  'ยโสธร': 46, 'ยะลา': 47, 'ร้อยเอ็ด': 48, 'ระนอง': 49, 'ระยอง': 50,
  'ราชบุรี': 51, 'ลพบุรี': 52, 'ลำปาง': 53, 'ลำพูน': 54, 'เลย': 55,
  'ศรีสะเกษ': 56, 'สกลนคร': 57, 'สงขลา': 58, 'สตูล': 59, 'สมุทรปราการ': 60,
  'สมุทรสงคราม': 61, 'สมุทรสาคร': 62, 'สระแก้ว': 63, 'สระบุรี': 64, 'สิงห์บุรี': 65,
  'สุโขทัย': 66, 'สุพรรณบุรี': 67, 'สุราษฎร์ธานี': 68, 'สุรินทร์': 69, 'หนองคาย': 70,
  'หนองบัวลำภู': 71, 'อ่างทอง': 72, 'อุดรธานี': 73, 'อุตรดิตถ์': 74, 'อุทัยธานี': 75,
  'อุบลราชธานี': 76, 'อำนาจเจริญ': 77,
};

/* ===================== SCREEN ===================== */
class _GraphScreenState extends State<GraphScreen> {
  late Future<List<_ProvincePm>> _futureTop;
  final int _topN = 10;

  // โหมด “ดูอันดับทั้งหมด”
  bool _showAll = false;
  bool _loadingAll = false;
  List<_ProvincePm> _allProvinces = [];
  String _search = '';

  // ✅ จังหวัดที่เลือกใช้ร่วมกันทั้ง Forecast และ Factor Compare
  String _selectedProvince = 'กรุงเทพมหานคร';

  @override
  void initState() {
    super.initState();
    _futureTop = _fetchTopProvinces(limit: _topN);
  }

  /* ---------------- APIs ---------------- */
  Future<List<_ProvincePm>> _fetchTopProvinces({int limit = 10}) async {
    final uri = Uri.parse('${AppStrings.apiGetTopPm25}?limit=$limit');
    final res = await http.get(uri);
    if (res.statusCode != 200) {
      throw Exception('โหลดข้อมูลไม่สำเร็จ: ${res.statusCode} ${res.body}');
    }
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final list = (body['data'] as List).cast<Map<String, dynamic>>();
    final items = list
        .map((e) => _ProvincePm(
              province: e['province']?.toString() ?? '-',
              weatherId: e['weatherId']?.toString() ?? '-',
              pm25: _toDouble(e['pm25']),
            ))
        .toList()
      ..sort((a, b) => b.pm25.compareTo(a.pm25));
    return items;
  }

  Future<void> _ensureAllLoaded() async {
    if (_allProvinces.isNotEmpty) return;
    setState(() => _loadingAll = true);
    try {
      _allProvinces = await _fetchTopProvinces(limit: 200);
    } finally {
      if (mounted) setState(() => _loadingAll = false);
    }
  }

  /* ---------------- Helpers ---------------- */
  Color _colorFor(double pm) {
    if (pm >= 75) return const Color(0xFFE53935);
    if (pm >= 50) return const Color(0xFFFF8F00);
    if (pm >= 25) return const Color(0xFFFFD600);
    if (pm >= 15) return const Color(0xFF7CB342);
    return const Color(0xFF29B6F6);
  }

  String _levelText(double pm) {
    if (pm >= 75) return 'อันตรายมาก';
    if (pm >= 50) return 'อันตราย';
    if (pm >= 25) return 'ปานกลาง';
    if (pm >= 15) return 'ดี';
    return 'ดีเยี่ยม';
  }

  Widget _legendDot(Color color, String label) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontSize: 12)),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.of(context).size.width < 360 ? 10.0 : 14.0;

    return Scaffold(
      appBar: AppBar(title: const Text('กราฟแสดงผล')),
      body: Padding(
        padding: EdgeInsets.all(pad),
        child: FutureBuilder<List<_ProvincePm>>(
          future: _futureTop,
          builder: (context, s) {
            if (s.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (s.hasError) {
              return Center(child: Text('เกิดข้อผิดพลาด: ${s.error}'));
            }
            final top = s.data ?? [];
            if (top.isEmpty) return const Center(child: Text('ไม่พบข้อมูล'));

            final data = top.take(_topN).toList();
            final maxVal = data.map((e) => e.pm25).reduce((a, b) => a > b ? a : b);
            final denom = maxVal == 0 ? 1.0 : maxVal;

            List<_ProvincePm> allVisible() {
              if (!_showAll) return data;
              final base = _allProvinces.isEmpty ? top : _allProvinces;
              if (_search.trim().isEmpty) return base;
              return base
                  .where((e) => e.province.toLowerCase().contains(_search.toLowerCase()))
                  .toList()
                ..sort((a, b) => b.pm25.compareTo(a.pm25));
            }

            return RefreshIndicator(
              onRefresh: () async {
                setState(() => _futureTop = _fetchTopProvinces(limit: _topN));
                if (_showAll) {
                  _allProvinces = [];
                  await _ensureAllLoaded();
                }
              },
              child: ListView(
                children: [
                  /* ---------------- Header + legend ---------------- */
                  Card(
                    elevation: 3,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: const [
                              Icon(Icons.bar_chart, color: Color(0xFFD85E5E)),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text('Top จังหวัดที่ค่า PM2.5 สูงสุด',
                                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text('หน่วย: µg/m³  •  แตะแถวเพื่อดูระดับความเสี่ยง',
                              style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 16, runSpacing: 6,
                            children: [
                              _legendDot(_colorFor(5), 'ดีเยี่ยม'),
                              _legendDot(_colorFor(16), 'ดี'),
                              _legendDot(_colorFor(30), 'ปานกลาง'),
                              _legendDot(_colorFor(55), 'อันตราย'),
                              _legendDot(_colorFor(80), 'อันตรายมาก'),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),

                  /* ---------------- Rank Card ---------------- */
                  Card(
                    elevation: 3,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                const Expanded(
                                  child: Text('จังหวัด', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                ),
                                const Text('PM2.5', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                const SizedBox(width: 8),
                                TextButton.icon(
                                  onPressed: () async {
                                    if (!_showAll) {
                                      await _ensureAllLoaded();
                                    }
                                    setState(() {
                                      _showAll = !_showAll;
                                      _search = '';
                                    });
                                  },
                                  icon: Icon(_showAll ? Icons.unfold_less : Icons.unfold_more),
                                  label: Text(_showAll ? 'ย่อลง' : 'ดูอันดับทั้งหมด'),
                                ),
                              ],
                            ),
                          ),
                          const Divider(height: 1),

                          if (_showAll) ...[
                            const SizedBox(height: 8),
                            TextField(
                              decoration: InputDecoration(
                                prefixIcon: const Icon(Icons.search),
                                hintText: 'ค้นหาชื่อจังหวัด...',
                                isDense: true,
                                filled: true,
                                fillColor: Colors.grey.shade100,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(color: Colors.grey.shade300),
                                ),
                              ),
                              onChanged: (v) => setState(() => _search = v),
                            ),
                            const SizedBox(height: 8),
                          ],

                          if (_showAll && _loadingAll)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 16),
                              child: Center(child: CircularProgressIndicator()),
                            )
                          else
                            ...allVisible().asMap().entries.map((entry) {
                              final i = entry.key;
                              final e = entry.value;

                              if (!_showAll) {
                                final w = e.pm25 / denom;
                                final barColor = _colorFor(e.pm25);
                                final level = _levelText(e.pm25);
                                return InkWell(
                                  onTap: () {
                                    ScaffoldMessenger.of(context)
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            '${e.province}\nPM2.5: ${e.pm25.toStringAsFixed(1)} µg/m³ • ระดับ: $level\nWeather_ID: ${e.weatherId}',
                                            style: const TextStyle(fontSize: 14),
                                          ),
                                          duration: const Duration(seconds: 3),
                                        ),
                                      );
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 10),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          flex: 4,
                                          child: Text(e.province,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          flex: 6,
                                          child: LayoutBuilder(
                                            builder: (context, c) {
                                              final full = c.maxWidth;
                                              final filled = full * w;
                                              return Stack(
                                                alignment: Alignment.centerLeft,
                                                children: [
                                                  Container(
                                                    height: 22,
                                                    decoration: BoxDecoration(
                                                      color: Colors.grey.shade200,
                                                      borderRadius: BorderRadius.circular(12),
                                                    ),
                                                  ),
                                                  AnimatedContainer(
                                                    duration: const Duration(milliseconds: 300),
                                                    height: 22,
                                                    width: filled.clamp(0, full),
                                                    decoration: BoxDecoration(
                                                      borderRadius: BorderRadius.circular(12),
                                                      gradient: LinearGradient(
                                                        colors: [barColor.withOpacity(0.95), barColor.withOpacity(0.75)],
                                                        begin: Alignment.centerLeft,
                                                        end: Alignment.centerRight,
                                                      ),
                                                    ),
                                                  ),
                                                  Positioned(
                                                    right: 6,
                                                    child: Text(
                                                      e.pm25.toStringAsFixed(1),
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        fontWeight: FontWeight.bold,
                                                        color: Colors.grey.shade800,
                                                        shadows: [Shadow(color: Colors.white.withOpacity(0.7), blurRadius: 4)],
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              );
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              } else {
                                final color = _colorFor(e.pm25);
                                final rank = i + 1;
                                return ListTile(
                                  dense: true,
                                  leading: CircleAvatar(
                                    radius: 15,
                                    backgroundColor: color.withOpacity(0.15),
                                    child: Text('$rank', style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.bold)),
                                  ),
                                  title: Text(e.province, maxLines: 1, overflow: TextOverflow.ellipsis),
                                  subtitle: Text('ระดับ: ${_levelText(e.pm25)} • Weather_ID: ${e.weatherId}',
                                      maxLines: 1, overflow: TextOverflow.ellipsis),
                                  trailing: Text(e.pm25.toStringAsFixed(1), style: const TextStyle(fontWeight: FontWeight.w600)),
                                );
                              }
                            }),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),

                  /* ---------------- Province Forecast 7 days ---------------- */
                  _ProvinceForecastCard(
                    selectedProvince: _selectedProvince,
                    onProvinceChanged: (p) => setState(() => _selectedProvince = p),
                  ),

                  const SizedBox(height: 10),

                  /* ---------------- Factor Compare (อิงจังหวัดเดียวกับ Forecast + ใช้ apiGetDashboardApp) ---------------- */
                  _FactorCompareCard(selectedProvince: _selectedProvince),

                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text('อัปเดตล่าสุด: ข้อมูลจาก API', style: TextStyle(fontSize: 11, color: Colors.grey[600])),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/* ------------- ดึง /api/dashboard/daily/app สำหรับจังหวัดที่เลือก (ไม่ใช้โทเคน) ------------- */
Future<List<_DailyAgg>> _fetchDailyDashboard({
  required String provinceName,
  int days = 7,
}) async {
  final pid = _provinceNameToId[provinceName.trim()];
  if (pid == null) {
    throw Exception('ไม่พบ Province_ID สำหรับ "$provinceName"');
  }

  final uri = Uri.parse(AppStrings.apiGetDashboardApp).replace(queryParameters: {
    'days': days.toString(),
    'province_id': pid.toString(),
  });

  final res = await http.get(uri);
  if (res.statusCode != 200) {
    debugPrint('[GET /dashboard/daily/app] ${res.statusCode} ${res.body}');
    throw Exception('โหลด /api/dashboard/daily/app ไม่สำเร็จ: ${res.statusCode}');
  }

  final body = jsonDecode(res.body) as Map<String, dynamic>;
  final list = (body['data'] as List?)?.cast<Map<String, dynamic>>() ?? const <Map<String, dynamic>>[];
  return list.map((e) => _DailyAgg.fromJson(e)).toList();
}

/* ======================= การ์ด: Forecast 7 วัน ======================= */
class _ProvinceForecastCard extends StatefulWidget {
  final String selectedProvince;
  final ValueChanged<String> onProvinceChanged;
  const _ProvinceForecastCard({
    required this.selectedProvince,
    required this.onProvinceChanged,
  });
  @override
  State<_ProvinceForecastCard> createState() => _ProvinceForecastCardState();
}

class _ProvinceForecastCardState extends State<_ProvinceForecastCard> {
  bool _loading = false;
  List<_ForecastPoint> _points = [];

  Future<void> _load() async {
    setState(() => _loading = true);
    final isBkk = widget.selectedProvince == 'กรุงเทพมหานคร';
    final body = {'areaTH': widget.selectedProvince, 'areaEN': isBkk ? 'Bangkok' : 'Thailand'};

    try {
      final res = await http.post(
        Uri.parse(AppStrings.apiGetTopPredictions1),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      );
      if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}: ${res.body}');
      final Map<String, dynamic> m = jsonDecode(res.body);

      final now = DateTime.now();
      final base = DateTime(now.year, now.month, now.day);
      double _val(dynamic x) => _toDouble(x);

      final vals = <double>[
        _val(m['Predicted_1d_pm25']),
        _val(m['Predicted_2d_pm25']),
        _val(m['Predicted_3d_pm25']),
        _val(m['Predicted_4d_pm25']),
        _val(m['Predicted_5d_pm25']),
        _val(m['Predicted_6d_pm25']),
        _val(m['Predicted_7d_pm25']),
      ];

      _points = [for (int i = 0; i < 7; i++) _ForecastPoint(base.add(Duration(days: i + 1)), vals[i])];
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('โหลดพยากรณ์ไม่สำเร็จ: $e')));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _ProvinceForecastCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedProvince != widget.selectedProvince) {
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.timeline, color: Color(0xFF6C6CE5)),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text('แนวโน้ม PM2.5 ล่วงหน้า 7 วัน',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                ),
                IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const Text('จังหวัด: ', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButton<String>(
                    value: widget.selectedProvince,
                    isExpanded: true,
                    items: _provinceNameToId.keys
                        .map((name) => DropdownMenuItem(value: name, child: Text(name)))
                        .toList(),
                    onChanged: (v) {
                      if (v == null) return;
                      widget.onProvinceChanged(v); // ✅ แจ้งไปยัง GraphScreen
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 240,
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _ForecastChart(points: _points),
            ),
          ],
        ),
      ),
    );
  }
}

/* ---------------- กราฟเส้น 7 วัน ---------------- */
class _ForecastChart extends StatelessWidget {
  final List<_ForecastPoint> points;
  const _ForecastChart({required this.points});

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return const Center(child: Text('ไม่มีข้อมูลพยากรณ์'));

    final xs = List<double>.generate(points.length, (i) => i.toDouble());
    final ys = points.map((e) => e.value).toList();
    final minY = 0.0;
    final rawMax = ys.reduce((a, b) => a > b ? a : b);
    final maxY = rawMax + (rawMax * 0.08) + 1;

    final spots = List.generate(points.length, (i) => FlSpot(xs[i], ys[i]));

    String _dLabel(DateTime d) => '${d.day}/${d.month}'; // d/M

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: (points.length - 1).toDouble(),
        minY: minY,
        maxY: maxY,
        gridData: FlGridData(
          show: true,
          verticalInterval: 1,
          horizontalInterval: ((maxY - minY) / 4).clamp(1, double.infinity),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            axisNameWidget: const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('วันที่', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
            ),
            axisNameSize: 18,
            sideTitles: SideTitles(
              showTitles: true,
              interval: 1,
              getTitlesWidget: (value, _) {
                final i = value.toInt().clamp(0, points.length - 1);
                return Text(_dLabel(points[i].day), style: const TextStyle(fontSize: 10));
              },
            ),
          ),
          leftTitles: AxisTitles(
            axisNameWidget: const Text('ปริมาณค่าฝุ่น PM2.5', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
            axisNameSize: 18,
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 42,
              getTitlesWidget: (v, _) => Text(v.toStringAsFixed(0), style: const TextStyle(fontSize: 10)),
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          enabled: true,
          handleBuiltInTouches: true,
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (touched) => touched.map((t) {
              final i = t.spotIndex;
              final d = points[i].day;
              return LineTooltipItem(
                '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}\n'
                'PM2.5: ${t.y.toStringAsFixed(2)}',
                const TextStyle(fontSize: 12, color: Colors.black),
              );
            }).toList(),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            color: Colors.deepPurple,
            barWidth: 2.8,
            dotData: const FlDotData(show: true),
            belowBarData: BarAreaData(show: true, color: Colors.deepPurple.withOpacity(0.12)),
          ),
        ],
      ),
    );
  }
}

/* ======================= Factor Compare (ใช้ apiGetDashboardApp) ======================= */
class _FactorCompareCard extends StatefulWidget {
  final String selectedProvince; // ✅ รับจังหวัดจาก GraphScreen
  const _FactorCompareCard({required this.selectedProvince});
  @override
  State<_FactorCompareCard> createState() => _FactorCompareCardState();
}

class _FactorCompareCardState extends State<_FactorCompareCard> {
  bool _loading = true;
  List<_DailyAgg> _rows = [];
  String _titleProvince = '-';

  // คีย์ที่สอดคล้องกับ API /api/dashboard/daily/app
  final List<String> _factorKeys = const [
    'avg_pm10', 'avg_temp', 'avg_humid', 'avg_rain', 'avg_wind', 'avg_index_car'
  ];
  String _selectedKey = 'avg_pm10';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _FactorCompareCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedProvince != widget.selectedProvince) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _titleProvince = widget.selectedProvince; // แสดงชื่อจังหวัดแม้โหลด fail
    });
    try {
      final data = await _fetchDailyDashboard(
        provinceName: widget.selectedProvince,
        days: 7,
      );
      _rows = data;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('โหลดข้อมูลปัจจัยไม่สำเร็จ: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _labelOf(String k) {
    switch (k) {
      case 'avg_pm10': return 'PM10';
      case 'avg_temp': return 'อุณหภูมิ';
      case 'avg_humid': return 'ความชื้นสัมพัทธ์';
      case 'avg_rain': return 'ปริมาณฝน';
      case 'avg_wind': return 'ความเร็วลม';
      case 'avg_index_car': return 'ดัชนีรถ';
      default: return k;
    }
  }

  String _unitOf(String k) {
    switch (k) {
      case 'avg_pm10':
      case 'avg_pm25':
        return 'µg/m³';
      case 'avg_temp':
        return '°C';
      case 'avg_humid':
        return '%';
      case 'avg_rain':
        return 'mm';
      case 'avg_wind':
        return 'm/s';
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.show_chart, color: Color(0xFF4E9C53)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('กราฟเปรียบเทียบปัจจัยกับ PM2.5 (จังหวัด: $_titleProvince)',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                ),
                IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Text('ปัจจัย: ', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(width: 8),
                DropdownButton<String>(
                  value: _selectedKey,
                  items: _factorKeys.map((k) => DropdownMenuItem(value: k, child: Text(_labelOf(k)))).toList(),
                  onChanged: (val) => setState(() => _selectedKey = val ?? _selectedKey),
                ),
                const Spacer(),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 300,
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : (_rows.isEmpty
                      ? Center(
                          child: Text(
                            'ไม่พบข้อมูลรายวันในช่วง 7 วันล่าสุด\n(จังหวัด: $_titleProvince)',
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 12, color: Colors.black54),
                          ),
                        )
                      : _FactorLineChartDaily(
                          rows: _rows,
                          factorKey: _selectedKey,
                          pmUnit: _unitOf('avg_pm25'),
                          fxUnit: _unitOf(_selectedKey),
                          fxLabel: _labelOf(_selectedKey),
                        )),
            ),
          ],
        ),
      ),
    );
  }
}

class _FactorLineChartDaily extends StatelessWidget {
  final List<_DailyAgg> rows;
  final String factorKey;
  final String pmUnit;
  final String fxUnit;
  final String fxLabel;

  const _FactorLineChartDaily({
    required this.rows,
    required this.factorKey,
    required this.pmUnit,
    required this.fxUnit,
    required this.fxLabel,
  });

  static const pmColor = Colors.red;
  static const fxColor = Colors.blue;

  List<double> _series(String key) {
    switch (key) {
      case 'avg_pm25': return rows.map((r) => r.pm25).toList();
      case 'avg_pm10': return rows.map((r) => r.pm10).toList();
      case 'avg_temp': return rows.map((r) => r.temp).toList();
      case 'avg_humid': return rows.map((r) => r.humid).toList();
      case 'avg_rain': return rows.map((r) => r.rain).toList();
      case 'avg_wind': return rows.map((r) => r.wind).toList();
      case 'avg_index_car': return rows.map((r) => r.indexCar).toList();
      default: return const <double>[];
    }
  }

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const Center(child: Text('ไม่มีข้อมูลเพียงพอ'));

    final pm = _series('avg_pm25');
    final fx = _series(factorKey);

    final pmSpots = List<FlSpot>.generate(rows.length, (i) => FlSpot(i.toDouble(), pm[i]));
    final fxSpots = List<FlSpot>.generate(rows.length, (i) => FlSpot(i.toDouble(), fx[i]));

    final all = [...pmSpots, ...fxSpots];
    final minY = all.map((s) => s.y).reduce((a, b) => a < b ? a : b);
    final maxY = all.map((s) => s.y).reduce((a, b) => a > b ? a : b);
    final pad = (maxY - minY).abs() < 1e-6 ? 1.0 : (maxY - minY) * 0.08;

    String _dLabel(int i) {
      final d = rows[i].day;
      return '${d.day}/${d.month}';
    }

    Widget legend() {
      Widget item(Color c, String text) => Row(children: [
            Container(width: 14, height: 3, color: c),
            const SizedBox(width: 6),
            Text(text, style: const TextStyle(fontSize: 12)),
          ]);

      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 6),
        child: Row(
          children: [
            item(pmColor, 'PM2.5 (${pmUnit.isNotEmpty ? pmUnit : ''})'),
            const SizedBox(width: 14),
            item(fxColor, '$fxLabel${fxUnit.isNotEmpty ? " ($fxUnit)" : ""}'),
          ],
        ),
      );
    }

    return Column(
      children: [
        legend(),
        Expanded(
          child: LineChart(
            LineChartData(
              minX: 0,
              maxX: (rows.length - 1).toDouble(),
              minY: minY - pad,
              maxY: maxY + pad,
              gridData: FlGridData(
                show: true,
                verticalInterval: 1,
                horizontalInterval: ((maxY - minY) / 4).clamp(1, double.infinity),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),

                // ✅ ชื่อแกน Y ซ้าย
                leftTitles: AxisTitles(
                  axisNameWidget: const Text('ค่าเฉลี่ยรายวัน',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                  axisNameSize: 18,
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 42,
                    getTitlesWidget: (v, _) => Text(v.toStringAsFixed(0), style: const TextStyle(fontSize: 10)),
                  ),
                ),

                // ✅ ชื่อแกน X = “วันที่”
                bottomTitles: AxisTitles(
                  axisNameWidget: const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text('วันที่', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                  ),
                  axisNameSize: 18,
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: 1,
                    getTitlesWidget: (value, _) {
                      final i = value.toInt().clamp(0, rows.length - 1);
                      return Padding(
                        padding: const EdgeInsets.only(top: 4.0),
                        child: Text(_dLabel(i), style: const TextStyle(fontSize: 10)),
                      );
                    },
                  ),
                ),

                // ✅ ใส่ชื่อแกนขวาเป็นชื่อปัจจัย + หน่วย (ไม่โชว์เลข)
                rightTitles: AxisTitles(
                  axisNameWidget: Text('$fxLabel${fxUnit.isNotEmpty ? " ($fxUnit)" : ""}',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                  axisNameSize: 18,
                  sideTitles: const SideTitles(showTitles: false),
                ),
              ),
              lineTouchData: LineTouchData(
                enabled: true,
                handleBuiltInTouches: true,
                touchTooltipData: LineTouchTooltipData(
                  getTooltipItems: (touched) => touched.map((t) {
                    final i = t.spotIndex;
                    final d = rows[i].day;
                    final isPM = t.barIndex == 0;
                    final name = isPM ? 'PM2.5' : fxLabel;
                    final unit = isPM ? pmUnit : fxUnit;
                    return LineTooltipItem(
                      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}\n'
                      '$name: ${t.y.toStringAsFixed(2)}${unit.isNotEmpty ? " $unit" : ""}',
                      const TextStyle(fontSize: 12, color: Colors.black),
                    );
                  }).toList(),
                ),
              ),
              lineBarsData: [
                LineChartBarData(
                  spots: pmSpots,
                  isCurved: true,
                  color: Colors.red,
                  barWidth: 2.8,
                  dotData: const FlDotData(show: false),
                ),
                LineChartBarData(
                  spots: fxSpots,
                  isCurved: true,
                  color: Colors.blue,
                  barWidth: 2.4,
                  dotData: const FlDotData(show: false),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
