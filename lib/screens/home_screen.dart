// lib/screens/home_screen.dart
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../constants/strings.dart';
import '../main.dart';
import '../service/fcm_topics.dart';

// ✅ เพิ่ม import สำหรับ AqiNotifier
import '../service/aqi_notifier.dart';

/// ========== คลาสคำแนะนำแบบละเอียด (วางระดับไฟล์) ==========
class DetailedAdvice {
  final String title;     // เช่น "AQI 132 (เริ่มมีผลกระทบ)" หรือ "PM2.5 28.0 µg/m³ (ปานกลาง)"
  final String subtitle;  // สรุประดับ เช่น "คุณภาพอากาศ: เริ่มมีผลกระทบ"
  final Color color;      // สีสำหรับหัวข้อ/ไฮไลต์
  final List<String> doList;
  final List<String> avoidList;
  final List<String> notes;

  const DetailedAdvice({
    required this.title,
    required this.subtitle,
    required this.color,
    required this.doList,
    required this.avoidList,
    required this.notes,
  });
}

class HomeScreen extends StatefulWidget {
  final Color backgroundColor;
  const HomeScreen({super.key, required this.backgroundColor});

  @override
  _HomeScreenState createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Map<String, dynamic>> _stations = [];
  List<double> pmValues = [];
  bool isLoading = true;

  String _closestStationName = "-1";
  String stationID = "-1";

  String aqi = "-1";
  String pm25 = "-1";

  String airTemperature = "-1";
  String relativeHumidity = "-1";
  String rainfall = "-1";

  String dateData = "-1";
  String dayData = "-1";

  int aqiValue = -1;
  String pmString = '-1';

  String imagePath = 'assets/images/building-red-wallpaper.png';
  Color backgroundColors = Colors.white;

  LatLng _currentLatLng = LatLng(0, 0);

  // ---------- โมดอล + ข้อความอธิบาย ----------
  final Map<String, String> _infoText = {
    'pm25':
        'ฝุ่น PM2.5 คือฝุ่นละอองขนาดเล็กกว่า 2.5 ไมครอน สามารถเข้าสู่ถุงลมและกระแสเลือดได้ง่าย '
            'แหล่งกำเนิดมาจากไอเสียยานพาหนะ การเผาไหม้ และอุตสาหกรรม ค่ายิ่งต่ำยิ่งดี '
            'ระดับสูงควรใส่หน้ากากกรองฝุ่น (เช่น P2/N95) และหลีกเลี่ยงกิจกรรมกลางแจ้งนาน ๆ',
    'aqi':
        'AQI (Air Quality Index) คือดัชนีสรุปคุณภาพอากาศ (0–500) ยิ่งต่ำยิ่งดี\n'
            'ช่วงทั่วไป: 0–25 ดีมาก, 26–50 ดี, 51–100 ปานกลาง, 101–200 เริ่มมีผลกระทบ, >200 อันตราย',
    'rain':
        'RAIN คือปริมาณฝนล่าสุด (มม. โดยทั่วไป) ฝนช่วยชะล้างฝุ่น ทำให้ PM2.5 ลดลงได้',
    'temp':
        'TEMPERATURE คืออุณหภูมิอากาศ (°C) ส่งผลต่อการยกตัวของอากาศและการเกิดปฏิกิริยาเคมีของมลพิษ',
    'humidity':
        'HUMIDITY คือความชื้นสัมพัทธ์ (%) ความชื้นสูงช่วยให้ฝุ่นจับตัวและตกเร็วขึ้น แต่ก็ทำให้รู้สึกอึดอัดมากขึ้นได้',
  };

  void _showInfoModal(
    BuildContext context, {
    required String title,
    required String content,
    Color? color, // เพิ่มสีหัวข้อได้
  }) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontFamily: 'NotoSansThai',
            color: color ?? Colors.black87,
          ),
        ),
        content: SingleChildScrollView(
          child: Text(
            content,
            style: const TextStyle(height: 1.5, fontFamily: 'NotoSansThai'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('ปิด'),
          ),
        ],
      ),
    );
  }

  // ---------- ตัวช่วยคำแนะนำแบบ “ยาว” ----------
  void _showDetailedAdviceDialog(DetailedAdvice ad) {
    _showInfoModal(
      context,
      color: ad.color,
      title: ad.title,
      content: [
        ad.subtitle,
        if (ad.doList.isNotEmpty) '\nควรทำ:\n• ${ad.doList.join('\n• ')}',
        if (ad.avoidList.isNotEmpty) '\nควรเลี่ยง:\n• ${ad.avoidList.join('\n• ')}',
        if (ad.notes.isNotEmpty) '\nข้อมูลเพิ่มเติม:\n• ${ad.notes.join('\n• ')}',
      ].join('\n'),
    );
  }

  DetailedAdvice _buildDetailedAqiAdvice({
    required int aqiValueNow,
    double? pmNow,
    double? humidityPercent,
    double? rainfallMm,
  }) {
    Color col;
    String level;
    if (aqiValueNow >= 201) {
      col = const Color(0xFFE53935);
      level = 'อันตราย';
    } else if (aqiValueNow >= 151) {
      col = const Color(0xFFF4511E);
      level = 'มีผลกระทบมาก';
    } else if (aqiValueNow >= 101) {
      col = const Color(0xFFFFB300);
      level = 'เริ่มมีผลกระทบ';
    } else if (aqiValueNow >= 51) {
      col = const Color(0xFF7CB342);
      level = 'ปานกลาง';
    } else {
      col = const Color(0xFF29B6F6);
      level = 'ดี/ดีมาก';
    }

    final doList = <String>[];
    final avoidList = <String>[];
    final notes = <String>[];

    if (aqiValueNow >= 201) {
      doList.addAll([
        'อยู่ในอาคารให้มากที่สุด เปิดเครื่องฟอกอากาศ (ตั้งค่า High/Auto)',
        'สวมหน้ากากมาตรฐาน P2/N95 เมื่อต้องออกนอกอาคาร',
        'ปิดช่องลมรั่วของประตู/หน้าต่าง ลดฝุ่นเล็ดรอดเข้า',
      ]);
      avoidList.addAll([
        'กิจกรรมกลางแจ้ง/ออกกำลังกายหนักทุกประเภท',
        'การเผากลางแจ้ง/ทำอาหารด้วยควันโดยไม่มีฮู้ด',
      ]);
      notes.addAll([
        'กลุ่มเสี่ยง (ผู้สูงอายุ เด็กเล็ก ตั้งครรภ์ โรคหัวใจ/ปอด) เฝ้าระวังอาการแน่นหน้าอก ไอ หายใจลำบาก',
        'สัตว์เลี้ยงไวต่อมลพิษ ควรให้อยู่ในอากาศกรองสะอาด',
      ]);
    } else if (aqiValueNow >= 151) {
      doList.addAll([
        'ลดเวลาทำกิจกรรมนอกอาคาร หากจำเป็นให้สวมหน้ากาก P2/N95',
        'เปิดเครื่องฟอกอากาศและปิดช่องลมรั่ว',
      ]);
      avoidList.addAll([
        'วิ่ง/ปั่นจักรยานกลางแจ้งยาว ๆ',
        'พื้นที่ควัน/ไอเสียหนาแน่น (ริมถนนใหญ่/จุดก่อสร้าง)',
      ]);
      notes.addAll([
        'กลุ่มเสี่ยงควรอยู่ในที่ร่มและสังเกตอาการผิดปกติ',
        'ถ้าระคายเคืองตา/คอ ให้ลดกิจกรรมทันที',
      ]);
    } else if (aqiValueNow >= 101) {
      doList.addAll([
        'ทำกิจกรรมกลางแจ้งได้สั้นลง และพักบ่อยขึ้น',
        'กลุ่มเสี่ยงพกหน้ากาก หากเริ่มมีอาการให้สวมทันที',
      ]);
      avoidList.add('กิจกรรมหนักยาวนานช่วงค่าพุ่งสูง');
      notes.add('ติดตามค่ารายชั่วโมง หากแนวโน้มสูงขึ้นให้ปรับแผน');
    } else if (aqiValueNow >= 51) {
      doList.addAll(['ทำกิจกรรมได้ตามปกติ', 'ตรวจค่าเป็นระยะ ช่วงเช้า/ค่ำ']);
      avoidList.add('อยู่พื้นที่จราจรหนาแน่นเกินจำเป็น');
      notes.add('เริ่มเตรียมหน้ากาก/ฟอกอากาศไว้ช่วงฤดูฝุ่น');
    } else {
      doList.add('เหมาะกับกิจกรรมกลางแจ้ง/ออกกำลังกายเต็มที่');
      avoidList.add('—');
      notes.add('ค่าอากาศดีมาก แต่อาจผันผวนตามช่วงเวลา คอยเช็คซ้ำได้');
    }

    if (pmNow != null) {
      if (pmNow >= 37.5) {
        notes.add('PM2.5 ค่อนข้างสูง: ผู้แพ้ง่ายควรพกหน้ากากเผื่อไว้');
      } else if (pmNow <= 15) {
        notes.add('PM2.5 ต่ำ: อากาศโดยรวมสบายขึ้นสำหรับกิจกรรมกลางแจ้ง');
      }
    }
    if (humidityPercent != null) {
      if (humidityPercent >= 80) {
        notes.add('ความชื้นสูง: อาจช่วยให้ฝุ่นตกเร็วขึ้น แต่รู้สึกอึดอัดได้');
      } else if (humidityPercent <= 40) {
        notes.add('ความชื้นต่ำ: คอ/จมูกแห้งง่าย ดื่มน้ำ/พกสเปรย์พ่นจมูก');
      }
    }
    if (rainfallMm != null && rainfallMm > 0) {
      notes.add('มีฝน: โดยมากช่วย “ชะล้างฝุ่น” ให้ลดลงชั่วคราว');
    }

    return DetailedAdvice(
      title: 'AQI $aqiValueNow ($level)',
      subtitle: 'คุณภาพอากาศ: $level',
      color: col,
      doList: doList,
      avoidList: avoidList,
      notes: notes,
    );
  }

  DetailedAdvice _buildDetailedPmAdvice({
    required double pmNow,
    int? aqiValueNow,
    double? humidityPercent,
    double? rainfallMm,
  }) {
    Color col;
    String level;
    if (pmNow >= 75) {
      col = const Color(0xFFE53935);
      level = 'อันตราย';
    } else if (pmNow >= 37.5) {
      col = const Color(0xFFFFB300);
      level = 'เริ่มมีผลกระทบ';
    } else if (pmNow >= 25) {
      col = const Color(0xFF7CB342);
      level = 'ปานกลาง';
    } else {
      col = const Color(0xFF29B6F6);
      level = 'ดี/ดีมาก';
    }

    final doList = <String>[];
    final avoidList = <String>[];
    final notes = <String>[];

    if (pmNow >= 75) {
      doList.addAll([
        'อยู่ในอาคาร/เปิดเครื่องฟอกอากาศ (แผ่น HEPA)',
        'สวมหน้ากาก P2/N95 เมื่อออกนอกอาคาร',
      ]);
      avoidList.addAll(['กิจกรรมกลางแจ้งหนักทุกชนิด', 'สัมผัสควัน/การเผา']);
      notes.add('กลุ่มเสี่ยงควรเฝ้าระวังอาการแน่นหน้าอก/หายใจลำบาก');
    } else if (pmNow >= 37.5) {
      doList.addAll(['ลดเวลานอกอาคาร', 'พกหน้ากากไว้ใช้เมื่อจำเป็น']);
      avoidList.add('ออกกำลังกายหนักกลางแจ้งเป็นเวลานาน');
      notes.add('ติดตามแนวโน้มรายชั่วโมง ถ้าพุ่งขึ้นให้เลี่ยงกิจกรรม');
    } else if (pmNow >= 25) {
      doList.addAll(['ทำกิจกรรมได้ แต่ถ้าแพ้ง่ายให้ลดเวลานอกอาคาร']);
      avoidList.add('อยู่ริมถนนควันจัดนาน ๆ');
      notes.add('เริ่มพร้อมอุปกรณ์ป้องกันฝุ่นในช่วงฤดูกาลเสี่ยง');
    } else {
      doList.add('กิจกรรมกลางแจ้งได้เต็มที่');
      avoidList.add('—');
      notes.add('อากาศดี เหมาะกับการออกกำลัง/วิ่ง/ปั่นจักรยาน');
    }

    if (humidityPercent != null && humidityPercent >= 80) {
      notes.add('ความชื้นสูง: อาจช่วยให้ฝุ่นจับตัวและตกลงเร็วขึ้น');
    }
    if (rainfallMm != null && rainfallMm > 0) {
      notes.add('มีฝน: โดยทั่วไปค่าฝุ่นจะลดลงชั่วคราวหลังฝน');
    }
    if (aqiValueNow != null && aqiValueNow >= 101) {
      notes.add('AQI สูงร่วมด้วย: ระวังผลกระทบโดยรวมต่อทางเดินหายใจ');
    }

    return DetailedAdvice(
      title: 'PM2.5 ${pmNow.toStringAsFixed(1)} µg/m³ ($level)',
      subtitle: 'ระดับฝุ่นละเอียด: $level',
      color: col,
      doList: doList,
      avoidList: avoidList,
      notes: notes,
    );
  }

  // ---------- แก้ Invalid Date: helper พาร์ส/ฟอร์แมต ----------
  DateTime? _tryParseDate(String? s) {
    if (s == null) return null;
    s = s.trim();
    if (s.isEmpty || s == "-1" || s == "N/A" || s == "\"N/A\"") return null;

    // ISO 8601
    final iso = DateTime.tryParse(s);
    if (iso != null) return iso.toLocal();

    // yyyy-MM-dd HH:mm:ss (DB common)
    try {
      return DateFormat('yyyy-MM-dd HH:mm:ss').parseUtc(s).toLocal();
    } catch (_) {}

    // epoch (sec/ms)
    final num? epoch = num.tryParse(s);
    if (epoch != null) {
      if (epoch > 1e12) {
        return DateTime.fromMillisecondsSinceEpoch(epoch.toInt()).toLocal();
      } else if (epoch > 1e9) {
        return DateTime.fromMillisecondsSinceEpoch((epoch * 1000).toInt())
            .toLocal();
      }
    }
    return null;
  }

  String _lastUpdatedText(String? raw) {
    final dt = _tryParseDate(raw) ?? DateTime.now(); // fallback: ตอนนี้
    final dateStr = DateFormat('d MMMM yyyy', 'th_TH').format(dt);
    return '$dateStr';
  }

  // ------------------ DATA ------------------
  Future<void> loadData() async {
    setState(() => isLoading = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final String? std = prefs.getString('stationID');
      final String? pd = prefs.getString('page');

      if (pd == "SearchPage" && std != null) {
        stationID = std;
        final stationData = await getStationId(stationID);

        if (stationData['status'] != false) {
          setState(() {
            aqi = stationData["AQILast"]?["AQI"]?["aqi"] ?? "-1";
            pm25 = stationData["AQILast"]?["PM25"]?["value"] ?? "-1";
          });

          // ✅ แจ้งเตือน AQI (เคส SearchPage)
          final stationLat = double.tryParse(stationData["lat"].toString());
          final stationLng = double.tryParse(stationData["long"].toString());
          await AqiNotifier.evaluateAqiForUser(
            aqi: int.tryParse(aqi) ?? -1,
            pm25: double.tryParse(pm25),
            lat: stationLat,
            lng: stationLng,
            // ====== ทดสอบให้เด้งแน่ ๆ ชั่วคราว ======
            // force: true,
          );

          final predictionData =
              await getTopPredictions(stationData['areaTH'], stationData['areaEN']);

          if (predictionData['status'] != false) {
            setState(() {
              _closestStationName = predictionData['Province_Name'];
              dateData = predictionData['created_at'];
              pmValues = extractPMValues(predictionData);
              checkValuePM();
            });

            if (_closestStationName != '-1' &&
                _closestStationName.trim().isNotEmpty) {
              await FcmTopics.subscribeToProvinceTopic(_closestStationName);
            }

            final weatherData = await setDistanceWeatherArea(
              double.tryParse(stationData["long"].toString()) ?? 0.0,
              double.tryParse(stationData["lat"].toString()) ?? 0.0,
            );

            if (weatherData['status'] != false) {
              setState(() {
                airTemperature = extractWeatherValue(
                    weatherData['station']['Observation']['AirTemperature']);
                relativeHumidity = extractWeatherValue(
                    weatherData['station']['Observation']['RelativeHumidity']);
                rainfall = extractWeatherValue(
                    weatherData['station']['Observation']['Rainfall']);
                setBackgroundColor();
              });
            } else {
              setState(() => _closestStationName = "-1");
            }
          } else {
            setState(() => _closestStationName = "-1");
          }
        } else {
          setState(() => _closestStationName = "-1");
        }
      } else {
        final dataAir4thai =
            await setDistanceAir4thaiArea(_currentLatLng.longitude, _currentLatLng.latitude);

        if (dataAir4thai['status'] != false) {
          setState(() {
            aqi = dataAir4thai['station']?["AQILast"]?["AQI"]?["aqi"] ?? "-1";
            pm25 = dataAir4thai['station']?["AQILast"]?["PM25"]?["value"] ?? "-1";
          });

          // ✅ แจ้งเตือน AQI (เคสจากพิกัดผู้ใช้)
          final stationLat = double.tryParse(dataAir4thai['station']!["lat"].toString());
          final stationLng = double.tryParse(dataAir4thai['station']!["long"].toString());
          await AqiNotifier.evaluateAqiForUser(
            aqi: int.tryParse(aqi) ?? -1,
            pm25: double.tryParse(pm25),
            lat: stationLat,
            lng: stationLng,
            // ====== ทดสอบให้เด้งแน่ ๆ ชั่วคราว ======
            // force: true,
          );

          final predictionData = await getTopPredictions(
            dataAir4thai['station']?['areaTH'],
            dataAir4thai['station']?['areaEN'],
          );

          if (predictionData['status'] != false) {
            setState(() {
              _closestStationName = predictionData['Province_Name'];
              dateData = predictionData['created_at'];
              pmValues = extractPMValues(predictionData);
              checkValuePM();
            });

            if (_closestStationName != '-1' &&
                _closestStationName.trim().isNotEmpty) {
              await FcmTopics.subscribeToProvinceTopic(_closestStationName);
            }

            final weatherData = await setDistanceWeatherArea(
              double.tryParse(dataAir4thai['station']!["long"].toString()) ?? 0.0,
              double.tryParse(dataAir4thai['station']!["lat"].toString()) ?? 0.0,
            );

            if (weatherData['status'] != false) {
              setState(() {
                airTemperature = extractWeatherValue(
                    weatherData['station']['Observation']['AirTemperature']);
                relativeHumidity = extractWeatherValue(
                    weatherData['station']['Observation']['RelativeHumidity']);
                rainfall =
                    extractWeatherValue(weatherData['station']['Observation']['Rainfall']);
                setBackgroundColor();
              });
            } else {
              setState(() => _closestStationName = "-1");
            }
          } else {
            setState(() => _closestStationName = "-1");
          }
        } else {
          setState(() => _closestStationName = "-1");
        }
      }
    } catch (_) {
      // logging
    } finally {
      setState(() => isLoading = false);
    }
  }

  void setBackgroundColor() {
    aqiValue = checkValueAqi(int.tryParse(aqi) ?? 0);
    if (aqiValue == 5) {
      backgroundColors = Colors.white;
      imagePath = "assets/images/building-red-wallpaper.png";
    } else if (aqiValue == 4) {
      backgroundColors = Colors.white;
      imagePath = "assets/images/building-orange-wallpaper.png";
    } else if (aqiValue == 3) {
      backgroundColors = Colors.white;
      imagePath = "assets/images/building-yellow-wallpaper.png";
    } else if (aqiValue == 2) {
      backgroundColors = Colors.white;
      imagePath = "assets/images/building-green-wallpaper.png";
    } else {
      backgroundColors = Colors.white;
      imagePath = "assets/images/building-blue-wallpaper.png";
    }
  }

  int checkValueAqi(int aqis) {
    if (aqis >= 201) return 5;
    if (aqis >= 101) return 4;
    if (aqis >= 51) return 3;
    if (aqis >= 26) return 2;
    return 1;
  }

  void checkValuePM() {
    if (pmValues.isEmpty) {
      pmString = "ต่ำกว่า 15.0";
      return;
    }
    if (pmValues[0] >= 75) {
      pmString = "มากกว่า 75.0";
    } else if (pmValues[0] >= 37.5) {
      pmString = "37.6 - 75.0";
    } else if (pmValues[0] >= 25) {
      pmString = "25.1 - 37.5";
    } else if (pmValues[0] >= 15) {
      pmString = "15.1 - 25.0";
    } else {
      pmString = "ต่ำกว่า 15.0";
    }
  }

  List<double> extractPMValues(Map<String, dynamic> data) {
    return [
      data["Predicted_1d_pm25"] ?? 0.0,
      data["Predicted_2d_pm25"] ?? 0.0,
      data["Predicted_3d_pm25"] ?? 0.0,
      data["Predicted_4d_pm25"] ?? 0.0,
      data["Predicted_5d_pm25"] ?? 0.0,
      data["Predicted_6d_pm25"] ?? 0.0,
      data["Predicted_7d_pm25"] ?? 0.0,
    ].map((e) => e is num ? e.toDouble() : 0.0).toList();
  }

  String extractWeatherValue(dynamic data) {
    if (data != null && data['_'] != null) {
      return double.tryParse(data['_'].toString())?.toString() ?? "-1";
    }
    return "-1";
  }

  Future<Map<String, dynamic>> getStationId(String stationID) async {
    final url = Uri.parse(AppStrings.apiGetAir4thaiStationId);
    try {
      final response = await http.post(url,
          headers: {'Content-Type': 'application/json'},
          body: json.encode({'stationID': stationID}));
      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        final errorData = json.decode(response.body);
        return {'status': false, 'message': errorData['message']};
      }
    } catch (_) {
      return {'status': false, 'message': 'An error occurred.'};
    }
  }

  Future<Map<String, dynamic>> getTopPredictions(
    String areaTH,
    String areaEN,
  ) async {
    final url = Uri.parse(AppStrings.apiGetTopPredictions1);
    try {
      final response = await http.post(url,
          headers: {'Content-Type': 'application/json'},
          body: json.encode({'areaTH': areaTH, 'areaEN': areaEN}));
      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        final errorData = json.decode(response.body);
        return {'status': false, 'message': errorData['message']};
      }
    } catch (_) {
      return {'status': false, 'message': 'An error occurred.'};
    }
  }

  Future<Map<String, dynamic>> setDistanceAir4thaiArea(
    double myLong,
    double myLat,
  ) async {
    final url = Uri.parse(AppStrings.apiSetDistanceAir4thaiArea);
    try {
      final response = await http.post(url,
          headers: {'Content-Type': 'application/json'},
          body: json.encode({'mylong': myLong, 'mylat': myLat}));
      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        final errorData = json.decode(response.body);
        return {'status': false, 'message': errorData['message']};
      }
    } catch (_) {
      return {'status': false, 'message': 'An error occurred.'};
    }
  }

  Future<Map<String, dynamic>> setDistanceWeatherArea(
    double myLong,
    double myLat,
  ) async {
    final url = Uri.parse(AppStrings.apiSetDistanceWeatherArea);
    try {
      final response = await http.post(url,
          headers: {'Content-Type': 'application/json'},
          body: json.encode({'mylong': myLong, 'mylat': myLat}));
      if (response.statusCode == 200) {
        return json.decode(response.body);
      } else {
        final errorData = json.decode(response.body);
        return {'status': false, 'message': errorData['message']};
      }
    } catch (_) {
      return {'status': false, 'message': 'An error occurred.'};
    }
  }

  // ------------------ INIT ------------------
  @override
  void initState() {
    super.initState();
    _initializeData();
  }

  Future<void> _initializeData() async {
    try {
      await initializeDateFormatting('th_TH', null);
      Intl.defaultLocale = 'th_TH';
    } catch (_) {}

    await getCurrentLocation();
    await _fetchAQIStations();
    await loadData();
  }

  Future<void> getCurrentLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }
    if (permission == LocationPermission.deniedForever) return;

    final position = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );

    _currentLatLng = LatLng(position.latitude, position.longitude);
  }

  // ===== FIXED: โหลดสถานี AQI จาก Air4Thai =====
  Future<void> _fetchAQIStations() async {
    final url = Uri.parse('http://air4thai.pcd.go.th/services/getNewAQI_JSON.php');
    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        final stationsList = (data['stations'] as List)
            .map<Map<String, dynamic>>((station) {
          final lat = double.tryParse(station["lat"].toString()) ?? 0.0;
          final long = double.tryParse(station["long"].toString()) ?? 0.0;
          return {
            "stationID": station["stationID"],
            "nameTH": station["nameTH"],
            "nameEN": station["nameEN"],
            "areaTH": station["areaTH"],
            "areaEN": station["areaEN"],
            "position": LatLng(lat, long),
            "date": _parseValue(station["AQILast"]?["date"]),
            "time": _parseValue(station["AQILast"]?["time"]),
            "aqi": _parseValue(station["AQILast"]?["AQI"]?["aqi"]),
            "PM25": _parseValue(station["AQILast"]?["PM25"]?["value"]),
            "PM10": _parseValue(station["AQILast"]?["PM10"]?["value"]),
            "O3": _parseValue(station["AQILast"]?["O3"]?["value"]),
            "CO": _parseValue(station["AQILast"]?["CO"]?["value"]),
            "NO2": _parseValue(station["AQILast"]?["NO2"]?["value"]),
            "SO2": _parseValue(station["AQILast"]?["SO2"]?["value"]),
          };
        }).toList();

        setState(() {
          _stations = stationsList;
        });
      }
    } catch (_) {
      // ignore error
    }
  }

  String _parseValue(dynamic value) {
    if (value == null || value == "-1") return "N/A";
    return value.toString();
  }

  // ------------------ UI ------------------
  @override
  Widget build(BuildContext context) {
    final screenH = MediaQuery.of(context).size.height;
    final screenW = MediaQuery.of(context).size.width;
    final scale = screenW > 600 ? 1.5 : 1.0;
    final metricScale = scale * 1.1;

    return Scaffold(
      backgroundColor: backgroundColors,
      body: Stack(
        children: [
          if (!isLoading)
            SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(10.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const SizedBox(height: 50),

                    // Header Forecast Card
                    _headerForecast(screenW, screenH, scale),

                    const SizedBox(height: 25),

                    // Metric Row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _buildBox(
                          "RAIN",
                          rainfall == "-1" ? "-" : "$rainfall%",
                          Icons.cloudy_snowing,
                          metricScale,
                          borderColor: const Color(0xFF000000),
                          borderWidth: 0.5,
                          onTap: () => _showInfoModal(
                            context,
                            title: 'RAIN',
                            content:
                                '${_infoText['rain']}\n\nค่าล่าสุด: ${rainfall == "-1" ? "-" : '$rainfall%'}',
                          ),
                        ),
                        const SizedBox(width: 10),
                        _buildBox(
                          "TEMPERATURE",
                          airTemperature == "-1" ? "-" : "$airTemperature °C",
                          Icons.thermostat,
                          metricScale,
                          borderColor: const Color(0xFF000000),
                          borderWidth: 0.5,
                          onTap: () => _showInfoModal(
                            context,
                            title: 'TEMPERATURE',
                            content:
                                '${_infoText['temp']}\n\nอุณหภูมิปัจจุบัน: ${airTemperature == "-1" ? "-" : '$airTemperature °C'}',
                          ),
                        ),
                        const SizedBox(width: 10),
                        _buildBox(
                          "HUMIDITY",
                          relativeHumidity == "-1" ? "-" : "$relativeHumidity%",
                          Icons.air,
                          metricScale,
                          borderColor: const Color(0xFF000000),
                          borderWidth: 0.5,
                          onTap: () => _showInfoModal(
                            context,
                            title: 'HUMIDITY',
                            content:
                                '${_infoText['humidity']}\n\nความชื้นสัมพัทธ์: ${relativeHumidity == "-1" ? "-" : '$relativeHumidity%'}',
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    // Title chip
                    Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 0, vertical: 5),
                      width: screenW * 0.55,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: const Color(0xFF000000), width: 0.5),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 5,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Center(
                        child: Text(
                          "การพยากรณ์ 7วัน ล่วงหน้า",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16 * scale,
                            fontFamily: "NotoSansThai",
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Forecast 7 days
                    Container(
                      height: (screenH - 150) / 4 * scale,
                      width: screenW * 0.9,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(
                            color: const Color(0xFF000000), width: 0.5),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.3),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: Text(
                              _lastUpdatedText(dateData),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.black87,
                                fontSize: 14 * scale,
                                fontWeight: FontWeight.bold,
                                fontFamily: "Inter",
                              ),
                            ),
                          ),
                          const SizedBox(height: 5),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: List.generate(7, (index) {
                                final today = DateTime.now();
                                final currentDay =
                                    today.add(Duration(days: index + 1));
                                final dateLabel =
                                    DateFormat('d MMM', 'th_TH')
                                        .format(currentDay);
                                final dayName =
                                    DateFormat.E('th_TH').format(currentDay);

                                final double pm =
                                    (pmValues.isNotEmpty &&
                                            index < pmValues.length)
                                        ? pmValues[index]
                                        : 0.0;

                                String iconPath;
                                if (pm >= 75) {
                                  iconPath = 'assets/icons/pm-5-icon.png';
                                } else if (pm >= 37.5) {
                                  iconPath = 'assets/icons/pm-3-icon.png';
                                } else if (pm >= 25) {
                                  iconPath = 'assets/icons/pm-2-icon.png';
                                } else if (pm >= 15) {
                                  iconPath = 'assets/icons/pm-2-icon.png';
                                } else {
                                  iconPath = 'assets/icons/pm-1-icon.png';
                                }

                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10.0),
                                  child: SizedBox(
                                    width: 50 * scale,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          "$dateLabel\n$dayName",
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: const Color(0xFF4A4949),
                                            fontSize: 12 * scale,
                                            fontWeight: FontWeight.bold,
                                            fontFamily: "NotoSansThai",
                                          ),
                                        ),
                                        const SizedBox(height: 5),
                                        Image.asset(iconPath,
                                            width: 40 * scale,
                                            height: 40 * scale),
                                        const SizedBox(height: 5),
                                        Text(
                                          pm.toStringAsFixed(1),
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: const Color(0xFF4A4949),
                                            fontSize: 14 * scale,
                                            fontWeight: FontWeight.bold,
                                            fontFamily: "Inter",
                                          ),
                                        ),
                                        const SizedBox(height: 1),
                                        Text(
                                          "PM2.5",
                                          style: TextStyle(
                                            color: const Color(0xFF4A4949),
                                            fontSize: 10 * scale,
                                            fontWeight: FontWeight.bold,
                                            fontFamily: "Inter",
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),
                  ],
                ),
              ),
            ),
          if (isLoading)
            Positioned.fill(
              child: Container(
                color: Colors.white,
                child: const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 80,
                        height: 80,
                        child: CircularProgressIndicator(
                          valueColor:
                              AlwaysStoppedAnimation<Color>(Color(0xFFFB8383)),
                          backgroundColor: Colors.white,
                          strokeWidth: 4.0,
                        ),
                      ),
                      SizedBox(height: 24),
                      Text(
                        "กำลังโหลด...",
                        style: TextStyle(
                          color: Color(0xFFFB8383),
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ===== Header Forecast Card =====
  Widget _headerForecast(double screenW, double screenH, double scale) {
    final cardH = (screenH + 280) / 3 * scale;
    final glassH = 100 * scale;
    final glassW = (screenW * 0.9 - 32 - 12) / 2;

    return Container(
      width: screenW * 0.9,
      height: cardH,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.3),
              blurRadius: 10,
              offset: const Offset(0, 4))
        ],
        image: DecorationImage(image: AssetImage(imagePath), fit: BoxFit.cover),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Spacer(),
                Text(
                  "FORECAST PM2.5",
                  style: TextStyle(
                    fontSize: 16 * scale,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Inter',
                    color: Colors.white,
                    shadows: [
                      Shadow(
                          color: Colors.black.withOpacity(0.5),
                          offset: const Offset(2, 2),
                          blurRadius: 5),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Location pill (tap to search)
            Center(
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => SearchPage(stations: _stations),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 6,
                            offset: const Offset(0, 3))
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.location_on, color: Colors.red),
                        const SizedBox(width: 6),
                        Text(
                          _closestStationName,
                          style: const TextStyle(
                            fontFamily: 'NotoSansThai',
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 12),

            // AQI | PM2.5
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _glassInfoCard(
                  scale: scale,
                  width: glassW,
                  height: glassH,
                  leading: SvgPicture.asset('assets/icons/cloud-haze-icon.svg',
                      width: 45 * scale, height: 45 * scale),
                  value: aqi,
                  label: 'AQI',
                  valueFontSize: 30 * scale,
                  labelFontSize: 14 * scale,
                  onTap: () {
                    final v = int.tryParse(aqi) ?? 0;
                    final pmNow = double.tryParse(pm25);
                    final humid = double.tryParse(relativeHumidity);
                    final rain = double.tryParse(rainfall);

                    final ad = _buildDetailedAqiAdvice(
                      aqiValueNow: v,
                      pmNow: pmNow,
                      humidityPercent: humid,
                      rainfallMm: rain,
                    );
                    _showDetailedAdviceDialog(ad);
                  },
                ),
                const SizedBox(width: 12),
                _glassNumberCard(
                  scale: scale,
                  width: glassW,
                  height: glassH,
                  value: (pm25 == "-1" ? "-" : pm25),
                  label: 'PM2.5',
                  valueFontSize: 30 * scale,
                  labelFontSize: 14 * scale,
                  onTap: () {
                    final pm = double.tryParse(pm25) ?? 0.0;
                    final v = int.tryParse(aqi);
                    final humid = double.tryParse(relativeHumidity);
                    final rain = double.tryParse(rainfall);

                    final ad = _buildDetailedPmAdvice(
                      pmNow: pm,
                      aqiValueNow: v,
                      humidityPercent: humid,
                      rainfallMm: rain,
                    );
                    _showDetailedAdviceDialog(ad);
                  },
                ),
              ],
            ),

            SizedBox(height: 15 * scale),

            // PM range pill
            Center(child: _pmCenterGlassPill(scale)),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }

  // --------- Glass & Metric helpers ----------
  Widget _glassInfoCard({
    required double scale,
    required Widget leading,
    required String value,
    required String label,
    double? width,
    double? height,
    double? valueFontSize,
    double? labelFontSize,
    VoidCallback? onTap,
  }) {
    final child = Container(
      width: width,
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.92),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.black.withOpacity(0.30), width: 1),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.18),
              blurRadius: 12,
              offset: const Offset(0, 6)),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          leading,
          const SizedBox(width: 10),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: TextStyle(
                  color: Colors.black87,
                  fontSize: (valueFontSize ?? 18 * scale),
                  fontWeight: FontWeight.w800,
                  fontFamily: 'Inter',
                ),
              ),
              Text(
                label,
                style: TextStyle(
                  color: Colors.black54,
                  fontSize: (labelFontSize ?? 12 * scale),
                  fontWeight: FontWeight.w700,
                  fontFamily: 'Inter',
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: child,
      ),
    );
  }

  Widget _glassNumberCard({
    required double scale,
    required String value,
    required String label,
    double? width,
    double? height,
    double? valueFontSize,
    double? labelFontSize,
    VoidCallback? onTap,
  }) {
    final child = Container(
      width: width,
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.92),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.black.withOpacity(0.30), width: 1),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.18),
              blurRadius: 12,
              offset: const Offset(0, 6)),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            value,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.black87,
              fontSize: (valueFontSize ?? 22 * scale),
              fontWeight: FontWeight.w800,
              fontFamily: 'Inter',
            ),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.black54,
              fontSize: (labelFontSize ?? 12 * scale),
              fontWeight: FontWeight.w700,
              fontFamily: 'Inter',
            ),
          ),
        ],
      ),
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: child,
      ),
    );
  }

  Widget _pmCenterGlassPill(double scale) {
    return Container(
      constraints: BoxConstraints(minWidth: 220 * scale, minHeight: 72 * scale),
      padding: EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.92),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.black.withOpacity(0.30), width: 1),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.18),
              blurRadius: 12,
              offset: const Offset(0, 6)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                pmString,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.black87,
                  fontSize: 28 * scale,
                  fontWeight: FontWeight.w800,
                  fontFamily: 'NotoSansThai',
                ),
              ),
            ),
          ),
          SizedBox(height: 2 * scale),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              'PM2.5',
              style: TextStyle(
                color: Colors.black54,
                fontSize: 16 * scale,
                fontWeight: FontWeight.w700,
                fontFamily: 'NotoSansThai',
              ),
            ),
          ),
          SizedBox(height: 6 * scale),
          Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'ช่วงค่าพยากรณ์ในอีก 1 วันข้างหน้า',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.black54,
                  fontSize: 16 * scale,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'NotoSansThai',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// กล่อง metric
  Widget _buildBox(
    String title,
    String subtitle,
    IconData icon,
    double scale, {
    Color? borderColor,
    double borderWidth = 2,
    VoidCallback? onTap,
  }) {
    final box = Container(
      height: 80 * scale,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border:
            borderColor != null ? Border.all(color: borderColor, width: borderWidth) : null,
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.3),
              blurRadius: 10,
              offset: const Offset(0, 4)),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18 * scale, color: const Color(0x66292928)),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: const Color(0xFF303030),
                    fontSize: 9 * scale,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ],
          ),
          const Spacer(),
          Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22 * scale,
                  fontWeight: FontWeight.w800,
                  fontFamily: 'Inter',
                  color: const Color(0xFF303030),
                  shadows: [
                    Shadow(
                      color: Colors.black.withOpacity(0.25),
                      offset: const Offset(0.2, 0.5),
                      blurRadius: 3.0,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );

    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: onTap,
          child: box,
        ),
      ),
    );
  }
}

// ---------------- Search Page ----------------
class SearchPage extends StatefulWidget {
  final List<Map<String, dynamic>> stations;
  const SearchPage({super.key, required this.stations});

  @override
  _SearchPageState createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _filteredStations = [];

  @override
  void initState() {
    super.initState();
    _filteredStations = widget.stations;
  }

  void _filterStations(String query) {
    final normalizedQuery = query.trim().toLowerCase();
    setState(() {
      _filteredStations = widget.stations.where((station) {
        final nameTH = station["nameTH"].toLowerCase();
        final nameEN = station["nameEN"].toLowerCase();
        return RegExp(normalizedQuery, caseSensitive: false).hasMatch(nameTH) ||
            RegExp(normalizedQuery, caseSensitive: false).hasMatch(nameEN);
      }).toList();
    });
  }

  Future<void> saveData(String stationID) async {
    final prefs = await SharedPreferences.getInstance();
    prefs.remove('stationID');
    prefs.remove('page');
    await prefs.setString('stationID', stationID);
    await prefs.setString('page', "SearchPage");
  }

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.of(context).size.width;
    final scale = screenW > 600 ? 1.5 : 1.0;

    return Scaffold(
      appBar: AppBar(title: const Text("เลือกสถานี"), centerTitle: true),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Text(
                "ค่าความเข้มของ PM 2.5",
                style: TextStyle(
                  fontSize: 24 * scale,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'NotoSansThai',
                  color: Colors.black,
                  shadows: [
                    Shadow(
                        color: Colors.black.withOpacity(0.6),
                        offset: const Offset(0, 1),
                        blurRadius: 5),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            FractionallySizedBox(
              widthFactor: 1.0,
              child: TextField(
                controller: _searchController,
                onChanged: _filterStations,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: Colors.grey[200],
                  hintText: "ค้นหาสถานี...",
                  hintStyle: const TextStyle(fontFamily: "NotoSansThai"),
                  suffixIcon: Icon(Icons.search, color: Colors.grey[600]),
                  contentPadding:
                      const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey[400]!),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: _filteredStations.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.location_off,
                              size: 80, color: Colors.grey[400]),
                          const SizedBox(height: 10),
                          Text("ไม่พบสถานี",
                              style: TextStyle(
                                  fontSize: 18, color: Colors.grey[600])),
                        ],
                      ),
                    )
                  : ListView.builder(
                      itemCount: _filteredStations.length,
                      itemBuilder: (context, index) {
                        return Card(
                          margin: const EdgeInsets.symmetric(vertical: 6),
                          elevation: 3,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                          child: ListTile(
                            leading: const Icon(Icons.location_on,
                                color: Color(0xFFD85E5E)),
                            title: Text(_filteredStations[index]["areaTH"],
                                style: const TextStyle(fontSize: 18)),
                            trailing:
                                const Icon(Icons.arrow_forward_ios, size: 16),
                            onTap: () async {
                              await saveData(_filteredStations[index]["stationID"]
                                  .toString());
                              await Future.delayed(
                                  const Duration(milliseconds: 500));
                              Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (context) => MainScreen()));
                            },
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
