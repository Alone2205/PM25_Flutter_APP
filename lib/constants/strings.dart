// lib/constants/strings.dart
class AppStrings {
  static const String appName = 'PM2.5 App';

  static const String urls = 'http://45.136.254.30:3000';
  static const String urls5000 = 'http://45.136.254.30:5000';

  static const String apiGetAir4thai = '$urls/api/get-air4thai';
  static const String apiGetAir4thaiStationId = '$urls/api/get-air4thai-station-id';
  static const String apiGetTopPredictions1 = '$urls/api/get-top-predictions-1';
  static const String apiSetDistanceWeatherArea = '$urls/api/set-distance-weather-area';
  static const String apiSetDistanceAir4thaiArea = '$urls/api/set-distance-air4thai-area';

  // ลงทะเบียน client/token (ของเดิม)
  static const String apiAddClient = '$urls/api/add_client';

  // (เดิม) เช็ค AQI แบบเก่า ถ้ายังใช้ที่อื่นอยู่ก็เก็บไว้
  static const String apiAqiCheck = '$urls/api/aqi/check';

  // ✅ ใหม่: แจ้งเตือน AQI แบบ on-demand
  static const String apiAqiNotify = '$urls/api/notify/aqi';

  static const String apiGetTopPm25 = '$urls/api/top-provinces/pm25';
  static const String apiProvinceBase = '$urls/api/provinces';
  static const String apiGetStandardProducts = '$urls/api/products/standard';
  static const String apiGetDashboardApp = '$urls/api/dashboard/daily/app';

  static String apiGetProvinceForecast7d(int provinceId) =>
      '$urls/api/provinces/$provinceId/forecast7d';

  static String apiGetProvinceForecast(int provinceId) =>
      '$urls/api/provinces/$provinceId/forecast';

  static String apiGetProvinceTimeseries(int provinceId) =>
      '$urls/api/provinces/$provinceId/timeseries';

  static const String apiChat = '$urls5000/chat';
}
