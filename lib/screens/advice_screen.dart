// lib/screens/advice_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../constants/strings.dart'; // ต้องมีค่า AppStrings.apiGetStandardProducts

// ───────────────────────────────────────────────────────────────────────────────
// Entry
// ───────────────────────────────────────────────────────────────────────────────
class AdviceScreen extends StatelessWidget {
  const AdviceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height;
    final w = MediaQuery.of(context).size.width;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFF7FAFF), Color(0xFFEFF4FF)],
            begin: Alignment.topCenter, end: Alignment.bottomCenter,
          ),
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.only(top: h * 0.07, left: 16, right: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Title pill
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: Colors.white.withOpacity(0.7),
                  boxShadow: [BoxShadow(
                    color: Colors.black.withOpacity(0.06), blurRadius: 20, offset: const Offset(0, 10),
                  )],
                  border: Border.all(color: Colors.white.withOpacity(0.8)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.info_rounded, color: Color(0xFF376AED)),
                    SizedBox(width: 10),
                    Text("Information",
                      style: TextStyle(color: Color(0xFF0D1B3E), fontSize: 22, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              _FancyImageCard(
                screenWidth: w, screenHeight: h,
                imagePath: "assets/images/advice-aqi-wallpaper.png",
                title: "ระดับคุณภาพอากาศตามค่า AQI",
                subtitle: "ค่า AQI และการแปลผล (อ่านง่าย • กดเพื่อดูรายละเอียด)",
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TopPage())),
                gradientColors: const [Color(0xFF405DE6), Color(0xFF5851DB)],
              ),
              const SizedBox(height: 18),

              _FancyImageCard(
                screenWidth: w, screenHeight: h,
                imagePath: "assets/images/advice-pm-wallpaper.jpg",
                title: "อุปกรณ์ป้องกันที่ได้รับมาตรฐาน",
                subtitle: "หน้ากาก/ฟิลเตอร์ที่ผ่านเกณฑ์",
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MidPage())),
                gradientColors: const [Color(0xFF11998E), Color(0xFF38EF7D)],
              ),
              const SizedBox(height: 18),

              _FancyImageCard(
                screenWidth: w, screenHeight: h,
                imagePath: "assets/images/advice-people-wallpaper.jpg",
                title: "คำแนะนำสำหรับกลุ่มเสี่ยง",
                subtitle: "ต้นเหตุ • ผลกระทบ • วิธีป้องกัน",
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BottomPage())),
                gradientColors: const [Color(0xFFFF512F), Color(0xFFF09819)],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────────────────────────
// Fancy card (thumbnail)
// ───────────────────────────────────────────────────────────────────────────────
class _FancyImageCard extends StatelessWidget {
  final double screenWidth, screenHeight;
  final String imagePath, title, subtitle;
  final VoidCallback onTap;
  final List<Color> gradientColors;

  const _FancyImageCard({
    required this.screenWidth, required this.screenHeight,
    required this.imagePath, required this.title, required this.subtitle,
    required this.onTap, required this.gradientColors,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.center,
      child: Material(
        color: Colors.transparent, borderRadius: BorderRadius.circular(18), clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap, splashColor: Colors.white.withOpacity(0.15),
          child: Container(
            width: screenWidth * 0.92, height: screenHeight * 0.22,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.10), blurRadius: 14, offset: const Offset(0, 8))],
              image: DecorationImage(image: AssetImage(imagePath), fit: BoxFit.cover),
            ),
            child: Stack(children: [
              Positioned.fill(child: DecoratedBox(
                decoration: BoxDecoration(gradient: LinearGradient(
                  begin: Alignment.topCenter, end: Alignment.bottomCenter,
                  colors: [Colors.black.withOpacity(0.05), Colors.black.withOpacity(0.35), Colors.black.withOpacity(0.55)],
                )),
              )),
              Positioned(bottom: 0, left: 0, right: 0, child: Container(
                height: 80,
                decoration: BoxDecoration(gradient: LinearGradient(
                  colors: gradientColors.map((c) => c.withOpacity(0.55)).toList(),
                  begin: Alignment.centerLeft, end: Alignment.centerRight,
                )),
              )),
              Positioned(left: 16, right: 16, bottom: 12, child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800,
                      shadows: [Shadow(color: Colors.black45, blurRadius: 6)],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(children: [
                    const Icon(Icons.arrow_forward_rounded, size: 16, color: Colors.white70),
                    const SizedBox(width: 6),
                    Expanded(child: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.w500),
                    )),
                  ]),
                ],
              )),
            ]),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────────────────────────
// TopPage (AQI) — ใช้การ์ดสรุป/ขยาย (เข้าถึงง่าย อ่านไว)
// ───────────────────────────────────────────────────────────────────────────────
class TopPage extends StatefulWidget {
  const TopPage({super.key});
  @override
  State<TopPage> createState() => _TopPageState();
}

class _TopPageState extends State<TopPage> {
  final Set<int> _expanded = <int>{};

  late final List<_AqiLevel> aqiLevels = [
    _AqiLevel(
      range: "0 - 25",
      title: "ระดับคุณภาพอากาศดีเยี่ยม",
      short: "ทำกิจกรรมกลางแจ้งได้ตามปกติ • เปิดหน้าต่างระบายอากาศได้",
      bullets: const [
        "ออกกำลังกายกลางแจ้งได้ตามปกติ",
        "เปิดหน้าต่างถ่ายเทอากาศ",
      ],
      color: const Color(0xFF00AEEF),
      icon: Icons.bubble_chart_rounded,
    ),
    _AqiLevel(
      range: "26 - 50",
      title: "ระดับคุณภาพอากาศดี",
      short: "ออกกำลังกายกลางแจ้งได้ • ผู้แพ้ง่ายควรสังเกตอาการและพกหน้ากาก",
      bullets: const [
        "กิจกรรมกลางแจ้งส่วนใหญ่ทำได้",
        "ผู้แพ้ง่ายพกหน้ากากไว้เมื่อมีอาการ",
      ],
      color: const Color(0xFF1DB954),
      icon: Icons.eco_rounded,
    ),
    _AqiLevel(
      range: "51 - 100",
      title: "ระดับคุณภาพอากาศปานกลาง",
      short: "กลุ่มเสี่ยงควรลดเวลานอกอาคาร • ติดตามค่า PM2.5",
      bullets: const [
        "เด็กเล็ก/ผู้สูงอายุ/ผู้ป่วยปอด-หัวใจ ลดกิจกรรมนอกอาคาร",
        "ติดตามค่า PM2.5 รายชั่วโมง",
      ],
      color: const Color(0xFFFFC542),
      icon: Icons.park_rounded,
    ),
    _AqiLevel(
      range: "101 - 200",
      title: "เริ่มมีผลกระทบต่อสุขภาพ",
      short: "ลดกิจกรรมหนัก • สวม N95/KN95 • ปิดประตูหน้าต่าง + ใช้ HEPA",
      bullets: const [
        "เลี่ยงวิ่ง/ปั่น/กิจกรรมใช้แรงกลางแจ้ง",
        "สวมหน้ากาก N95/KN95 ให้กระชับ",
        "ปิดประตูหน้าต่าง และใช้เครื่องฟอกอากาศ HEPA",
        "ผู้ป่วยปอด/หัวใจพกยาที่จำเป็น",
      ],
      color: const Color(0xFFFF8A00),
      icon: Icons.warning_amber_rounded,
    ),
    _AqiLevel(
      range: "200 ขึ้นไป",
      title: "มีผลกระทบต่อสุขภาพ",
      short: "หลีกเลี่ยงออกนอกอาคาร • สวม N95/KN95 ตลอดเมื่อจำเป็น • ใช้ HEPA และซีลห้อง",
      bullets: const [
        "อยู่ในอาคารให้มากที่สุด",
        "ต้องออกนอกอาคารให้สวม N95/KN95 ตลอดเวลา",
        "ใช้เครื่องฟอก HEPA และซีลช่องลมรั่ว",
        "มีอาการผิดปกติทางเดินหายใจ/หัวใจ → พบแพทย์",
      ],
      color: const Color(0xFFE53935),
      icon: Icons.health_and_safety_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height;

    return Scaffold(
      appBar: AppBar(
        title: const Text("AQI Information"),
        elevation: 0,
        flexibleSpace: const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF376AED), Color(0xFF4AB1F1)],
              begin: Alignment.topLeft, end: Alignment.bottomRight,
            ),
          ),
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFF9FBFF), Color(0xFFF2F6FF)],
            begin: Alignment.topCenter, end: Alignment.bottomCenter,
          ),
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: h * 0.02),
          child: Column(
            children: [
              // การ์ดรายการ AQI
              ...List.generate(aqiLevels.length, (i) {
                final lv = aqiLevels[i];
                final isOpen = _expanded.contains(i);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: AqiTile(
                    level: lv,
                    expanded: isOpen,
                    onToggle: () => setState(() {
                      if (isOpen) { _expanded.remove(i); } else { _expanded.add(i); }
                    }),
                  ),
                );
              }),

              const SizedBox(height: 10),
              // Legend + หมายเหตุ
              _LegendRow(levels: aqiLevels),
              const SizedBox(height: 12),
              _NoteBox(
                text:
                    "คำแนะนำ: เมื่อ AQI > 100 ควรลดกิจกรรมนอกอาคาร สวมหน้ากากกรองอนุภาค (เช่น P2/KN95) "
                    "และติดตามค่า PM2.5 แบบรายชั่วโมง",
              ),
              const SizedBox(height: 6),
              const Text(
                "อ้างอิง: กองจัดการคุณภาพอากาศและเสียง กรมควบคุมมลพิษ",
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.black87),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────────────────────────
// Model + Tile
// ───────────────────────────────────────────────────────────────────────────────
class _AqiLevel {
  final String range;
  final String title;
  final String short;
  final List<String> bullets;
  final Color color;
  final IconData icon;

  _AqiLevel({
    required this.range,
    required this.title,
    required this.short,
    required this.bullets,
    required this.color,
    required this.icon,
  });
}

class AqiTile extends StatelessWidget {
  final _AqiLevel level;
  final bool expanded;
  final VoidCallback onToggle;

  const AqiTile({super.key, required this.level, required this.expanded, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;

    return Semantics(
      label: 'ระดับ AQI ${level.range}: ${level.title}',
      button: true,
      child: Material(
        color: Colors.white,
        elevation: 2,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onToggle,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // แถบสีระดับ
              Container(width: 8, height: expanded ? null : 84, color: level.color),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // แถวบน: ไอคอน + range + caret
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 14,
                            backgroundColor: level.color.withOpacity(0.12),
                            child: Icon(level.icon, color: level.color, size: 18),
                          ),
                          const SizedBox(width: 8),
                          Text(level.range,
                              style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: Colors.black87)),
                          const Spacer(),
                          Icon(expanded ? Icons.expand_less : Icons.expand_more, color: Colors.black54),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(level.title, style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w700, color: Colors.black87)),
                      const SizedBox(height: 6),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.tips_and_updates, size: 16, color: Colors.black54),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(level.short, style: t.bodyMedium?.copyWith(height: 1.35, color: Colors.black87)),
                          ),
                        ],
                      ),
                      if (expanded) ...[
                        const SizedBox(height: 8),
                        const Divider(height: 1),
                        const SizedBox(height: 8),
                        ...level.bullets.map((b) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('•  ', style: TextStyle(fontWeight: FontWeight.bold)),
                              Expanded(child: Text(b, style: const TextStyle(height: 1.35))),
                            ],
                          ),
                        )),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LegendRow extends StatelessWidget {
  final List<_AqiLevel> levels;
  const _LegendRow({required this.levels});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10, runSpacing: 8,
      children: levels.map((lv) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: lv.color, borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 6),
          Text(lv.range, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        ],
      )).toList(),
    );
  }
}

class _NoteBox extends StatelessWidget {
  final String text;
  const _NoteBox({required this.text});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF7E6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFFECB3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.tips_and_updates_rounded, color: Color(0xFFF59E0B)),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 12.5, color: Color(0xFF6B4E16), height: 1.35))),
        ],
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────────────────────────
// MidPage — อุปกรณ์มาตรฐานจาก API (เดิม)
// ───────────────────────────────────────────────────────────────────────────────
class MidPage extends StatefulWidget {
  const MidPage({super.key});
  @override
  State<MidPage> createState() => _MidPageState();
}

class _MidPageState extends State<MidPage> {
  final _qCtrl = TextEditingController();
  bool _loading = true;
  List<_StdProduct> _items = [];
  int _limit = 20, _offset = 0;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _fetch(reset: true);
  }

  Future<void> _fetch({bool reset = false}) async {
    if (reset) { _offset = 0; _items = []; }
    setState(() => _loading = true);

    final uri = Uri.parse(AppStrings.apiGetStandardProducts).replace(queryParameters: {
      'limit': _limit.toString(),
      'offset': _offset.toString(),
      if (_query.isNotEmpty) 'q': _query,
    });

    try {
      final res = await http.get(uri);
      if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      final data = (body['data'] as List).cast<Map<String, dynamic>>();
      final more = data.map((j) => _StdProduct.fromJson(j)).toList();

      setState(() { _items.addAll(more); _offset += _limit; _loading = false; });
    } catch (e) {
      setState(() => _loading = false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('โหลดรายการอุปกรณ์ไม่สำเร็จ: $e')));
    }
  }

  @override
  void dispose() { _qCtrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("อุปกรณ์ป้องกันที่ได้รับมาตรฐาน"), elevation: 0,
        flexibleSpace: const DecoratedBox(
          decoration: BoxDecoration(gradient: LinearGradient(
            colors: [Color(0xFF11998E), Color(0xFF38EF7D)], begin: Alignment.topLeft, end: Alignment.bottomRight,
          )),
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(gradient: LinearGradient(
          colors: [Color(0xFFF7FAFF), Color(0xFFEFF4FF)], begin: Alignment.topCenter, end: Alignment.bottomCenter,
        )),
        child: Column(children: [
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _qCtrl,
              decoration: InputDecoration(
                hintText: 'ค้นหา (เช่น N95, หน้ากาก, ฟิลเตอร์ ฯลฯ)',
                prefixIcon: const Icon(Icons.search),
                isDense: true, filled: true, fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300)),
              ),
              onSubmitted: (v) { _query = v.trim(); _fetch(reset: true); },
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async => _fetch(reset: true),
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                itemCount: _items.length + 1,
                itemBuilder: (_, i) {
                  if (i < _items.length) {
                    final p = _items[i];
                    return _ProductCard(
                      product: p,
                      onCopyLink: () async {
                        await Clipboard.setData(ClipboardData(text: p.link ?? ''));
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('คัดลอกลิงก์แล้ว')));
                      },
                    );
                  }
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Center(
                      child: _loading
                          ? const CircularProgressIndicator()
                          : OutlinedButton.icon(
                              onPressed: () => _fetch(),
                              icon: const Icon(Icons.expand_more),
                              label: const Text('โหลดเพิ่มเติม'),
                            ),
                    ),
                  );
                },
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _StdProduct {
  final int id;
  final String name;
  final String? details;
  final double? price;
  final String? link;
  final String? picture;
  final String? timestamp;

  _StdProduct({
    required this.id, required this.name, this.details, this.price, this.link, this.picture, this.timestamp,
  });

  factory _StdProduct.fromJson(Map<String, dynamic> j) => _StdProduct(
    id: (j['id'] as num?)?.toInt() ?? 0,
    name: j['name']?.toString() ?? '-',
    details: j['details']?.toString(),
    price: (j['price'] as num?)?.toDouble(),
    link: j['link']?.toString(),
    picture: j['picture']?.toString(),
    timestamp: j['timestamp']?.toString(),
  );
}

class _ProductCard extends StatelessWidget {
  final _StdProduct product;
  final VoidCallback onCopyLink;
  const _ProductCard({required this.product, required this.onCopyLink});

  Future<void> _openLink(BuildContext context) async {
    final raw = product.link ?? '';
    if (raw.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ไม่พบลิงก์ของสินค้า')));
      return;
    }
    final uri = Uri.tryParse((raw.startsWith('http://') || raw.startsWith('https://')) ? raw : 'https://$raw');
    if (uri == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ลิงก์ไม่ถูกต้อง')));
      return;
    }
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('เปิดลิงก์ไม่สำเร็จ')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final img = product.picture;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _openLink(context),
        onLongPress: onCopyLink,
        child: Card(
          elevation: 3, margin: const EdgeInsets.symmetric(vertical: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 86, height: 86, color: Colors.grey.shade200,
                  child: (img == null || img.isEmpty)
                      ? const Icon(Icons.image_not_supported_outlined, size: 28, color: Colors.grey)
                      : Image.network(img, fit: BoxFit.cover),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Text(product.name, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
                  const SizedBox(width: 8),
                  IconButton(tooltip: 'เปิดลิงก์', icon: const Icon(Icons.open_in_new_rounded, size: 20),
                    onPressed: () => _openLink(context)),
                ]),
                const SizedBox(height: 4),
                if (product.details != null && product.details!.isNotEmpty)
                  Text(product.details!, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: Colors.grey.shade700)),
                const SizedBox(height: 6),
                Row(children: [
                  const Icon(Icons.verified_rounded, size: 16, color: Color(0xFF2DD4BF)),
                  const SizedBox(width: 6),
                  const Text('ได้มาตรฐาน', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                  const Spacer(),
                  if (product.price != null)
                    Text('${product.price!.toStringAsFixed(0)} ฿',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF0D9488))),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  OutlinedButton.icon(onPressed: onCopyLink, icon: const Icon(Icons.link), label: const Text('คัดลอกลิงก์')),
                  const SizedBox(width: 8),
                  if (product.timestamp != null)
                    Text(product.timestamp!.split('.').first.replaceAll('T', ' '),
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                ]),
              ])),
            ]),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────────────────────────────────────────────────────────
/* BottomPage — คำแนะนำกลุ่มเสี่ยง (เดิม) */
// ───────────────────────────────────────────────────────────────────────────────
class BottomPage extends StatelessWidget {
  const BottomPage({super.key});

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height;

    return Scaffold(
      appBar: AppBar(
        title: const Text("คำแนะนำสำหรับกลุ่มเสี่ยง"),
        elevation: 0, backgroundColor: const Color(0xFFFF512F),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(colors: [Color(0xFFFFFFF), Color(0xFFFFFFF)],
              begin: Alignment.topCenter, end: Alignment.bottomCenter),
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16, h * 0.02, 16, 24),
          child: Column(children: const [
            _SectionCard(
              icon: Icons.local_fire_department_rounded,
              title: "PM2.5 เกิดจากอะไร?",
              bullets: [
                "การเผาไหม้จากเครื่องยนต์ดีเซล/เบนซิน (ท่อไอเสีย)",
                "โรงงานอุตสาหกรรม/การผลิตพลังงาน",
                "การเผาในที่โล่ง: เผาขยะ เผาไร่ ไฟป่า",
                "ฝุ่นทุติยภูมิจากปฏิกิริยาเคมีในอากาศ",
                "กิจกรรมก่อสร้าง/ฝุ่นถนน (ร่วมกับลมพัดพา)",
              ],
              tip: "ช่วงฤดูแล้งและอากาศนิ่ง ฝุ่นจะสะสมมากเป็นพิเศษ ควรติดตามดัชนีรายชั่วโมง",
              color: Color(0xFFFFF0E7),
            ),
            SizedBox(height: 14),
            _SectionCard(
              icon: Icons.warning_amber_rounded,
              title: "ผลกระทบต่อกลุ่มเสี่ยง",
              color: Color(0xFFFFF8E7),
              customChild: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _SubHeader(text: "เด็กเล็ก"),
                _Bullet(text: "ติดเชื้อทางเดินหายใจง่าย • ไอ/หอบบ่อย • การทำงานของปอดชะงัก"),
                SizedBox(height: 8),
                _SubHeader(text: "ผู้สูงอายุ"),
                _Bullet(text: "เสี่ยงกำเริบของโรคปอดอุดกั้นเรื้อรัง/หืด • เพิ่มความเสี่ยงโรคหัวใจและหลอดเลือด"),
                SizedBox(height: 8),
                _SubHeader(text: "หญิงตั้งครรภ์"),
                _Bullet(text: "อาจสัมพันธ์กับทารกน้ำหนักแรกเกิดต่ำและภาวะแทรกซ้อนบางชนิด"),
                SizedBox(height: 8),
                _SubHeader(text: "ผู้ป่วยโรคเรื้อรัง (ปอด/หัวใจ)"),
                _Bullet(text: "แน่นหน้าอก หายใจลำบาก เจ็บหน้าอก ใจเต้นเร็ว/ผิดจังหวะ อาการกำเริบ"),
              ]),
              tip: "หากมีอาการมากขึ้น เช่น แน่นหน้าอกหายไม่หาย/หายใจมีเสียงวี้ด ควรรีบพบแพทย์",
            ),
            SizedBox(height: 14),
            _SectionCard(
              icon: Icons.health_and_safety_rounded,
              title: "วิธีการป้องกัน",
              color: Color(0xFFE8FFF4),
              customChild: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _SubHeader(text: "หลักทั่วไป"),
                _Bullet(text: "สวมหน้ากาก N95/KN95 ให้กระชับ ลดรั่วซึม"),
                _Bullet(text: "ปิดประตู/หน้าต่างช่วงค่าฝุ่นสูง เปิดเมื่อคุณภาพอากาศดี"),
                _Bullet(text: "ใช้เครื่องฟอกอากาศ (HEPA) ตามขนาดห้อง"),
                _Bullet(text: "เช็กค่า PM2.5 ก่อนออกนอกบ้าน หลีกเลี่ยงกิจกรรมกลางแจ้งหนัก"),
                _Bullet(text: "ดื่มน้ำมากพอ พักผ่อนให้เพียงพอ"),
                SizedBox(height: 8),
                _SubHeader(text: "คำแนะนำเฉพาะกลุ่ม"),
                _Bullet(text: "เด็กเล็ก: จำกัดเวลานอกบ้าน เตรียมหน้ากากที่เหมาะกับใบหน้า"),
                _Bullet(text: "ผู้สูงอายุ: พกยาที่ใช้ประจำ หลีกเลี่ยงเดินทางช่วงพีก"),
                _Bullet(text: "ผู้ป่วยหอบหืด/COPD: ใช้ยาพ่นตามแพทย์สั่ง พกยาฉุกเฉิน และวางแผนการออกกำลัง"),
                _Bullet(text: "หญิงตั้งครรภ์: หลีกเลี่ยงพื้นที่ค่าฝุ่นสูงนานๆ และพบแพทย์ตามนัด"),
              ]),
              tip: "ถ้าห้องอับอากาศและไม่ใช้ฟอกอากาศเป็นเวลานาน ควรเปิดระบายอากาศช่วงที่ค่าฝุ่นต่ำ",
            ),
            SizedBox(height: 10),
            _NoteBox(text:
              "เกณฑ์ง่ายๆ: หาก AQI/PM2.5 ขึ้นสีส้มขึ้นไป ให้ลดกิจกรรมนอกบ้านและใช้หน้ากากมาตรฐาน"),
          ]),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<String>? bullets;
  final String? tip;
  final Color? color;
  final Widget? customChild;

  const _SectionCard({
    super.key,
    required this.icon,
    required this.title,
    this.bullets,
    this.tip,
    this.color,
    this.customChild,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: color ?? Colors.white,
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, color: Colors.black87),
            const SizedBox(width: 10),
            Expanded(child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
          ]),
          const SizedBox(height: 10),
          if (bullets != null) ...bullets!.map((b) => _Bullet(text: b)),
          if (customChild != null) customChild!,
          if (tip != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity, padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.7),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.black12),
              ),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.info_outline, size: 18, color: Colors.black54),
                const SizedBox(width: 8),
                Expanded(child: Text(tip!, style: const TextStyle(fontSize: 13.5, height: 1.35, color: Colors.black87))),
              ]),
            ),
          ],
        ]),
      ),
    );
  }
}

class _SubHeader extends StatelessWidget {
  final String text;
  const _SubHeader({required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(text, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
    );
  }
}

class _Bullet extends StatelessWidget {
  final String text;
  const _Bullet({required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text("• ", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 14.5, height: 1.35))),
      ]),
    );
  }
}
