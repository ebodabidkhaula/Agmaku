import 'dart:convert';
import 'package:http/http.dart' as http;

class City {
  const City({required this.id, required this.name, required this.province});
  final String id;
  final String name;
  final String province;
  String get label => province.isEmpty ? name : name + ', ' + province;

  factory City.fromJson(Map<String, dynamic> json) => City(
    id: (json['regency_id'] ?? json['kabupaten_id'] ?? json['id'] ?? '').toString(),
    name: (json['regency_name'] ?? json['kabupaten_name'] ?? json['name'] ?? json['lokasi'] ?? 'Kota').toString(),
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
    date: _date(json['date'] ?? json['tanggal_lengkap']),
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
  factory HijriToday.fromJson(Map<String, dynamic> json) {
    final day = _int(json['day']);
    final month = _int(json['month']);
    final year = _int(json['year']);
    if (day < 1 || day > 30 || month < 1 || month > 12 || year < 1) {
      throw const FormatException('Tanggal Hijriah dari API tidak valid.');
    }
    return HijriToday(day: day, month: month,
      monthName: (json['month_name'] ?? 'Hijriah').toString(), year: year);
  }
}

class HijriDay {
  const HijriDay({
    required this.gregorianDate,
    required this.hijriDay,
    required this.hijriMonth,
    required this.hijriYear,
    required this.weekday,
    this.source = '',
  });

  final DateTime gregorianDate;
  final int hijriDay;
  final int hijriMonth;
  final int hijriYear;
  final String weekday, source;

  factory HijriDay.fromJson(Map<String, dynamic> json) {
    final gregorian = _date(json['gregorian'] ?? json['gregorian_date']);
    final hijri = (json['hijri'] ?? json['hijri_date'] ?? '').toString().split('-');
    if (hijri.length != 3 || _int(hijri[0]) < 1 || _int(hijri[1]) < 1 || _int(hijri[1]) > 12 || _int(hijri[2]) < 1 || _int(hijri[2]) > 30) {
      throw const FormatException('Tanggal Hijriah dari API tidak valid.');
    }
    return HijriDay(
      gregorianDate: gregorian,
      hijriYear: hijri.isNotEmpty ? _int(hijri[0]) : 0,
      hijriMonth: hijri.length > 1 ? _int(hijri[1]) : 0,
      hijriDay: hijri.length > 2 ? _int(hijri[2]) : 0,
      weekday: (json['weekday'] ?? '').toString(),
      source: (json['source'] ?? '').toString(),
    );
  }
}

int _int(dynamic value) => int.tryParse(value.toString()) ?? 0;

DateTime _date(dynamic value) {
  final raw = value.toString();
  final parsed = DateTime.tryParse(raw);
  if (parsed == null || raw.length != 10 ||
      _dateKey(parsed) != raw) {
    throw const FormatException('Tanggal Masehi dari API tidak valid.');
  }
  return parsed;
}

String _dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class IslamicApi {
  static const String _configuredKey = String.fromEnvironment('API_INDONESIA_KEY');
  static const String _publicBase = 'https://api.myquran.com/v2';
  final String _key;
  static const String _prayerBase = 'https://use.apiindonesia.id/api/v1';
  static const String _calendarBase = 'https://api.mabims.dev/api/v1';
  final http.Client _client;
  List<City>? _citiesCache;
  final Map<String, List<PrayerDay>> _prayerCache = {};
  IslamicApi({http.Client? client, String? apiKey})
      : _client = client ?? http.Client(), _key = (apiKey ?? _configuredKey).trim();
  bool get hasApiKey => _key.isNotEmpty;
  String get prayerSource => hasApiKey ? 'API Indonesia (API key)' : 'myQuran (API publik)';
  Map<String, String> get _headers => {'Accept': 'application/json', if (hasApiKey) 'x-api-key': _key};
  final Map<String, List<HijriDay>> _calendarCache = {};

  Future<dynamic> _get(Uri uri, {Map<String, String>? headers}) async {
    final response = await _client.get(uri, headers: headers).timeout(const Duration(seconds: 25));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final status = response.statusCode;
      if (status == 401 || status == 403) {
        throw Exception('Akses API ditolak (HTTP $status). Periksa API key atau izin akses.');
      }
      if (status == 429) throw Exception('Batas permintaan API tercapai. Coba lagi nanti.');
      if (status == 404) return null;
      throw Exception('Layanan API tidak tersedia (HTTP $status). Coba lagi atau pilih tanggal lain.');
    }
    return jsonDecode(response.body);
  }

  Future<List<City>> getCities() async {
    if (_citiesCache != null) return _citiesCache!;
    final json = await _get(Uri.parse(hasApiKey ? '$_prayerBase/sholat/list-kota' : '$_publicBase/sholat/kota/semua'), headers: _headers);
    final raw = json is Map<String, dynamic> ? json['data'] : null;
    if (raw is! List) throw const FormatException('Format daftar kota tidak dikenali.');
    final cities = {for (final c in raw.whereType<Map<String, dynamic>>().map(City.fromJson)) if (c.id.isNotEmpty) c.id: c}.values.toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    if (cities.isEmpty) throw const FormatException('Daftar kota dari API kosong.');
    _citiesCache = cities;
    return cities;
  }

  Future<List<PrayerDay>> getMonthlyPrayer(String cityId, int year, int month) async {
    final cacheKey = cityId + '-' + year.toString() + '-' + month.toString();
    if (_prayerCache.containsKey(cacheKey)) return _prayerCache[cacheKey]!;
    final uri = hasApiKey
        ? Uri.parse('$_prayerBase/sholat/monthly').replace(queryParameters: {
            'kabupaten_id': cityId, 'tahun': '$year', 'bulan': '$month',
          })
        : Uri.parse('$_publicBase/sholat/jadwal/$cityId/$year/${month.toString().padLeft(2, '0')}');
    final json = await _get(uri, headers: _headers);
    if (json == null || (json is Map && json['status'] == false && json['data'] == null)) return [];
    final data = json is Map<String, dynamic> ? json['data'] : null;
    final raw = hasApiKey ? data : (data is Map ? data['jadwal'] : null);
    if (raw is! List) throw const FormatException('Format jadwal salat tidak dikenali.');
    final schedules = raw.map((row) => PrayerDay.fromJson(Map<String, dynamic>.from(row as Map)))
        .where((row) => row.date.year == year && row.date.month == month).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    if (schedules.isNotEmpty) _prayerCache[cacheKey] = schedules;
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

  Future<HijriToday> getHijriForDate(DateTime date) async {
    final uri = Uri.parse('$_calendarBase/convert').replace(queryParameters: {
      'date': _dateKey(date), 'calendar': 'gregorian', 'retro': 'true',
    });
    final json = await _get(uri);
    if (json is! Map<String, dynamic> || json['output'] is! Map<String, dynamic>) {
      throw const FormatException('Tanggal Hijriah tidak tersedia.');
    }
    return HijriToday.fromJson(json['output'] as Map<String, dynamic>);
  }

  Future<List<HijriDay>> getHijriMonth(
    int year,
    int month, {
    String calendar = 'hijri',
  }) async {
    final key = '$calendar-$year-$month';
    if (_calendarCache.containsKey(key)) return _calendarCache[key]!;
    final uri = Uri.parse('$_calendarBase/month').replace(queryParameters: {
      'year': year.toString(),
      'month': month.toString(),
      'calendar': calendar, 'retro': 'true',
    });
    final json = await _get(uri);
    final raw = json is Map<String, dynamic> ? json['items'] : null;
    if (raw is! List) throw const FormatException('Format kalender Hijriah tidak dikenali.');
    final days = raw.map((row) => HijriDay.fromJson(Map<String, dynamic>.from(row as Map)))
        .where((day) => calendar == 'hijri'
            ? day.hijriYear == year && day.hijriMonth == month
            : day.gregorianDate.year == year && day.gregorianDate.month == month)
        .toList()..sort((a, b) => a.gregorianDate.compareTo(b.gregorianDate));
    if (days.isNotEmpty) _calendarCache[key] = days;
    return days;
  }

  void dispose() => _client.close();
}