import 'dart:convert';
import 'package:http/http.dart' as http;

class City {
  const City({required this.id, required this.name, required this.province});
  final String id;
  final String name;
  final String province;
  String get label => province.isEmpty ? name : name + ', ' + province;

  factory City.fromJson(Map<String, dynamic> json) => City(
    id: (json['regency_id'] ?? json['kabupaten_id'] ?? '').toString(),
    name: (json['regency_name'] ?? json['kabupaten_name'] ?? json['name'] ?? 'Kota').toString(),
    province: (json['province_name'] ?? '').toString(),
  );
}

class PrayerDay {
  const PrayerDay({
    required this.date, required this.imsak, required this.subuh,
    required this.terbit, required this.dhuha, required this.dzuhur,
    required this.ashar, required this.maghrib, required this.isya,
  });
  final DateTime date;
  final String imsak, subuh, terbit, dhuha, dzuhur, ashar, maghrib, isya;

  factory PrayerDay.fromJson(Map<String, dynamic> json) => PrayerDay(
    date: DateTime.tryParse((json['date'] ?? '').toString()) ?? DateTime.now(),
    imsak: (json['imsyak'] ?? json['imsak'] ?? '--:--').toString(),
    subuh: (json['shubuh'] ?? json['subuh'] ?? '--:--').toString(),
    terbit: (json['terbit'] ?? '--:--').toString(),
    dhuha: (json['dhuha'] ?? '--:--').toString(),
    dzuhur: (json['dzuhur'] ?? json['zuhur'] ?? '--:--').toString(),
    ashar: (json['ashr'] ?? json['ashar'] ?? '--:--').toString(),
    maghrib: (json['maghrib'] ?? '--:--').toString(),
    isya: (json['isya'] ?? '--:--').toString(),
  );
}

class HijriToday {
  const HijriToday({required this.day, required this.month, required this.monthName, required this.year});
  final int day, month, year;
  final String monthName;
  factory HijriToday.fromJson(Map<String, dynamic> json) => HijriToday(
    day: _int(json['day']),
    month: _int(json['month']),
    monthName: (json['month_name'] ?? 'Hijriah').toString(),
    year: _int(json['year']),
  );
}

class HijriDay {
  const HijriDay({
    required this.gregorianDate,
    required this.hijriDay,
    required this.hijriMonth,
    required this.hijriYear,
    required this.weekday,
  });

  final DateTime gregorianDate;
  final int hijriDay;
  final int hijriMonth;
  final int hijriYear;
  final String weekday;

  factory HijriDay.fromJson(Map<String, dynamic> json) {
    final gregorian = DateTime.tryParse(
      (json['gregorian'] ?? json['gregorian_date'] ?? '').toString(),
    ) ?? DateTime.now();
    final hijri = (json['hijri'] ?? json['hijri_date'] ?? '').toString().split('-');
    return HijriDay(
      gregorianDate: gregorian,
      hijriYear: hijri.isNotEmpty ? _int(hijri[0]) : 0,
      hijriMonth: hijri.length > 1 ? _int(hijri[1]) : 0,
      hijriDay: hijri.length > 2 ? _int(hijri[2]) : 0,
      weekday: (json['weekday'] ?? '').toString(),
    );
  }
}

int _int(dynamic value) => int.tryParse(value.toString()) ?? 0;

class IslamicApi {
  static const String _key = String.fromEnvironment('API_INDONESIA_KEY');
  static const String _prayerBase = 'https://use.apiindonesia.id/api/v1';
  static const String _calendarBase = 'https://api.mabims.dev/api/v1';
  final http.Client _client;
  List<City>? _citiesCache;
  final Map<String, List<PrayerDay>> _prayerCache = {};
  IslamicApi({http.Client? client}) : _client = client ?? http.Client();
  bool get hasApiKey => _key.trim().isNotEmpty;

  Future<dynamic> _get(Uri uri, {Map<String, String>? headers}) async {
    final response = await _client.get(uri, headers: headers).timeout(const Duration(seconds: 25));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      var detail = response.body;
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) detail = (decoded['message'] ?? decoded['error'] ?? response.body).toString();
      } catch (_) {}
      throw Exception('API ' + response.statusCode.toString() + ': ' + detail);
    }
    return jsonDecode(response.body);
  }

  void _requireKey() {
    if (!hasApiKey) {
      throw StateError('API key belum dipasang. Jalankan dengan --dart-define=API_INDONESIA_KEY=KEY_ANDA.');
    }
  }

  Future<List<City>> getCities() async {
    _requireKey();
    if (_citiesCache != null) return _citiesCache!;
    final json = await _get(Uri.parse('$_prayerBase/sholat/list-kota'), headers: {'x-api-key': _key});
    final raw = json is Map<String, dynamic> ? json['data'] : null;
    if (raw is! List) throw const FormatException('Format daftar kota tidak dikenali.');
    final cities = raw.whereType<Map<String, dynamic>>().map(City.fromJson).where((c) => c.id.isNotEmpty).toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    _citiesCache = cities;
    return cities;
  }

  Future<List<PrayerDay>> getMonthlyPrayer(String cityId, int year, int month) async {
    _requireKey();
    final cacheKey = cityId + '-' + year.toString() + '-' + month.toString();
    if (_prayerCache.containsKey(cacheKey)) return _prayerCache[cacheKey]!;
    final uri = Uri.parse('$_prayerBase/sholat/monthly').replace(queryParameters: {
      'kabupaten_id': cityId, 'tahun': year.toString(), 'bulan': month.toString(),
    });
    final json = await _get(uri, headers: {'x-api-key': _key});
    final raw = json is Map<String, dynamic> ? json['data'] : null;
    if (raw is! List) throw const FormatException('Format jadwal salat tidak dikenali.');
    final schedules = raw.whereType<Map<String, dynamic>>().map(PrayerDay.fromJson).toList();
    _prayerCache[cacheKey] = schedules;
    return schedules;
  }

  Future<HijriToday> getHijriToday() async {
    final uri = Uri.parse('$_calendarBase/today').replace(queryParameters: {'tz': 'Asia/Jakarta'});
    final json = await _get(uri);
    if (json is! Map<String, dynamic> || json['output'] is! Map<String, dynamic>) {
      throw const FormatException('Format tanggal Hijriah tidak dikenali.');
    }
    return HijriToday.fromJson(json['output'] as Map<String, dynamic>);
  }

  Future<List<HijriDay>> getHijriMonth(
    int year,
    int month, {
    String calendar = 'hijri',
  }) async {
    final uri = Uri.parse('$_calendarBase/month').replace(queryParameters: {
      'year': year.toString(),
      'month': month.toString(),
      'calendar': calendar,
    });
    final json = await _get(uri);
    final raw = json is Map<String, dynamic> ? json['items'] : null;
    if (raw is! List) throw const FormatException('Format kalender Hijriah tidak dikenali.');
    return raw.whereType<Map<String, dynamic>>().map(HijriDay.fromJson).toList();
  }

  void dispose() => _client.close();
}