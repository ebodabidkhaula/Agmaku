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
    this.fromEquran = false,
  });
  final DateTime date;
  final bool fromEquran;
  final String imsak, subuh, terbit, dhuha, dzuhur, ashar, maghrib, isya;

  factory PrayerDay.fromJson(Map<String, dynamic> json, {bool fromEquran = false}) => PrayerDay(
    fromEquran: fromEquran,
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

// These shortcuts do not determine the last selectable year.
const ramadanYears = {2025: 1446, 2026: 1447, 2027: 1448};
const minHijriYear = 1365;

class HijriLimit {
  const HijriLimit(this.year, this.month);
  final int year, month;
  int get lastRamadan => month >= 9 ? year : year - 1;
  int monthsIn(int y) => y < minHijriYear || y > year ? 0 : (y == year ? month : 12);
  bool allows(int y, int m) => m >= 1 && m <= monthsIn(y);
}

class RamadanSchedule {
  const RamadanSchedule(this.times, this.equranDates, this.warning);
  final Map<DateTime, PrayerDay> times;
  final Set<DateTime> equranDates;
  final String? warning;
}

String _location(String name) {
  final normalized = name.toUpperCase()
      .replaceAll(RegExp(r'[^A-Z0-9]+'), ' ').trim()
      .replaceFirst(RegExp(r'^KABUPATEN (ADMINISTRASI )?'), 'KAB ')
      .replaceFirst('KOTA ADMINISTRASI ', 'KOTA ');
  return switch (normalized) {
    'DKI JAKARTA' || 'D K I JAKARTA' || 'DAERAH KHUSUS JAKARTA' ||
    'DAERAH KHUSUS IBUKOTA JAKARTA' || 'DK JAKARTA' => 'JAKARTA',
    'DAERAH ISTIMEWA YOGYAKARTA' || 'D I YOGYAKARTA' => 'DI YOGYAKARTA',
    _ => normalized,
  };
}

bool _validTime(String value) =>
    RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$').hasMatch(value);

bool _complete(PrayerDay? day) => day != null &&
    _validTime(day.imsak) && _validTime(day.subuh) && _validTime(day.maghrib);

class _ScheduleError implements Exception {
  const _ScheduleError(this.status);
  final int status;
  @override
  String toString() => 'Jadwal tidak tersedia untuk periode ini (HTTP $status).';
}

class IslamicApi {
  static const String _configuredKey = String.fromEnvironment('API_INDONESIA_KEY');
  final String _key;
  static const String _prayerBase = 'https://use.apiindonesia.id/api/v1';
  static const String _calendarBase = 'https://api.mabims.dev/api/v1';
  final http.Client _client;
  List<City>? _citiesCache;
  final Map<String, List<PrayerDay>> _prayerCache = {};
  IslamicApi({http.Client? client, String? apiKey, DateTime Function()? clock})
      : _clock = clock ?? DateTime.now, _client = client ?? http.Client(), _key = (apiKey ?? _configuredKey).trim();
  final DateTime Function() _clock;
  DateTime get today => _clock();
  DateTime get firstDate => DateTime(1945);
  DateTime get lastDate => DateTime(today.year + 1, 12, 31);
  bool allowsDate(DateTime date) => date.year >= firstDate.year && date.year <= lastDate.year;

  final Map<int, HijriLimit> _limits = {};
  Future<HijriLimit> hijriLimit() async {
    final end = lastDate;
    final cached = _limits[end.year];
    if (cached != null) return cached;
    try {
      final h = await getHijriForDate(end);
      return _limits[end.year] = HijriLimit(h.year, h.month);
    } on Exception {
      // Gregorian month requests do not depend on a Hijri limit.
      final rows = await getHijriMonth(end.year, 12, calendar: 'gregorian');
      final last = rows.where((d) => d.gregorianDate.day == 31).firstOrNull;
      if (last == null) rethrow;
      return _limits[end.year] = HijriLimit(last.hijriYear, last.hijriMonth);
    }
  }

  bool get hasApiKey => _key.isNotEmpty;
  String get prayerSource => 'API Indonesia';
  Map<String, String> get _headers {
    if (!hasApiKey) {
      throw StateError('Isi API_INDONESIA_KEY di .env.agamaku, lalu hentikan aplikasi dan jalankan ulang dengan F5.');
    }
    return {'Accept': 'application/json', 'x-api-key': _key};
  }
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
      if ((status == 400 || status == 422) && uri.path.endsWith('/sholat/monthly')) {
        throw _ScheduleError(status);
      }
      throw Exception('Layanan API tidak tersedia (HTTP $status). Coba lagi atau pilih tanggal lain.');
    }
    return jsonDecode(response.body);
  }

  Future<List<City>> getCities() async {
    if (_citiesCache != null) return _citiesCache!;
    final json = await _get(Uri.parse('$_prayerBase/sholat/list-kota'), headers: _headers);
    final raw = json is Map<String, dynamic> ? json['data'] : null;
    if (raw is! List) throw const FormatException('Format daftar kota tidak dikenali.');
    final cities = {for (final c in raw.whereType<Map<String, dynamic>>().map(City.fromJson)) if (c.id.isNotEmpty) c.id: c}.values.toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    if (cities.isEmpty) throw const FormatException('Daftar kota dari API kosong.');
    _citiesCache = cities;
    return cities;
  }

  Future<List<PrayerDay>> getMonthlyPrayer(String cityId, int year, int month) async {
    if (month < 1 || month > 12 || !allowsDate(DateTime(year, month))) {
      throw RangeError('Pilih bulan dari 1945 sampai Desember ${lastDate.year}.');
    }
    final cacheKey = cityId + '-' + year.toString() + '-' + month.toString();
    if (_prayerCache.containsKey(cacheKey)) return _prayerCache[cacheKey]!;
    final uri = Uri.parse('$_prayerBase/sholat/monthly').replace(queryParameters: {
      'kabupaten_id': cityId, 'tahun': '$year', 'bulan': '$month',
    });
    final json = await _get(uri, headers: _headers);
    if (json == null || (json is Map && json['status'] == false && json['data'] == null)) return [];
    final raw = json is Map<String, dynamic> ? json['data'] : null;
    if (raw == null && json is Map && json.containsKey('data')) return [];
    if (raw is! List) throw const FormatException('Format jadwal salat tidak dikenali.');
    final schedules = raw.map((row) => PrayerDay.fromJson(Map<String, dynamic>.from(row as Map)))
        .where((row) => row.date.year == year && row.date.month == month).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    if (schedules.isNotEmpty) {
      _prayerCache[cacheKey] = schedules;
    }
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
    if (!allowsDate(date)) throw RangeError('Tanggal di luar rentang jadwal.');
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
    if (month < 1 || month > 12) throw RangeError.range(month, 1, 12);
    if (calendar == 'hijri') {
      if (!(await hijriLimit()).allows(year, month)) {
        throw RangeError('Bulan Hijriah di luar rentang jadwal.');
      }
    } else if (calendar != 'gregorian' || !allowsDate(DateTime(year, month))) {
      throw RangeError('Bulan Masehi di luar rentang jadwal.');
    }
    final key = '${lastDate.year}-$calendar-$year-$month';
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
        .where((day) => allowsDate(day.gregorianDate))
        .where((day) => calendar == 'hijri'
            ? day.hijriYear == year && day.hijriMonth == month
            : day.gregorianDate.year == year && day.gregorianDate.month == month)
        .toList()..sort((a, b) => a.gregorianDate.compareTo(b.gregorianDate));
    if (days.isNotEmpty) _calendarCache[key] = days;
    return days;
  }

  // The imsakiyah endpoint has no year argument. Only accept exact civil
  // dates requested by the MABIMS calendar, never match by Ramadan day alone.
  final Map<String, List<String>> _regions = {};

  Future<List<String>> _regionNames(String service, String path, [String? province]) async {
    final uri = Uri.https('equran.id', '/api/v2/$service/$path',
        province == null ? null : {'provinsi': province});
    final key = uri.toString();
    if (_regions.containsKey(key)) return _regions[key]!;
    final json = await _get(uri);
    final raw = json is Map ? json['data'] : null;
    if (raw is! List) return [];
    final names = raw.whereType<String>().toList();
    if (names.isNotEmpty) _regions[key] = names;
    return names;
  }

  Future<(String, String)?> _region(City city, String service) async {
    final provinces = await _regionNames(service, 'provinsi');
    final province = provinces.where((p) =>
        _location(p) == _location(city.province)).firstOrNull;
    if (province == null) return null;
    final cities = await _regionNames(service, 'kabkota', province);
    var name = cities.where((c) => _location(c) == _location(city.name)).firstOrNull;
    // Some providers group all five administrative cities under Kota Jakarta.
    if (name == null && _location(province) == 'JAKARTA' &&
        RegExp(r'^KOTA (ADM )?JAKARTA (PUSAT|UTARA|SELATAN|BARAT|TIMUR)$')
            .hasMatch(_location(city.name))) {
      name = cities.where((c) => _location(c) == 'KOTA JAKARTA').firstOrNull;
    }
    if (name == null) return null;
    return (province, name);
  }

  final Map<String, List<PrayerDay>> _historyCache = {};

  Future<List<PrayerDay>> _history(City city, int year, int month) async {
    final key = '${city.id}-$year-$month';
    if (_historyCache.containsKey(key)) return _historyCache[key]!;
    final region = await _region(city, 'shalat');
    if (region == null) return [];
    final (province, name) = region;
    final json = await _get(Uri.https('equran.id', '/api/v2/shalat', {
      'provinsi': province, 'kabkota': name, 'tahun': '$year', 'bulan': '$month',
    }));
    final data = json is Map ? json['data'] : null;
    if (data is! Map || data['jadwal'] is! List ||
        _int(data['tahun']) != year || _int(data['bulan']) != month ||
        _location('${data['provinsi']}') != _location(province) ||
        _location('${data['kabkota']}') != _location(name)) return [];
    final rows = <PrayerDay>[];
    for (final row in (data['jadwal'] as List).whereType<Map<String, dynamic>>()) {
      final n = _int(row['tanggal']);
      final date = DateTime(year, month, n);
      if (n < 1 || date.month != month) continue;
      final full = row['tanggal_lengkap'] ?? row['date'];
      if (full != null && full != _dateKey(date)) continue;
      final entry = PrayerDay.fromJson({...row, 'date': _dateKey(date)}, fromEquran: true);
      if (_complete(entry)) rows.add(entry);
    }
    if (rows.isNotEmpty) _historyCache[key] = rows;
    return rows;
  }

  // Supplement past dates only after the authenticated request. Never
  // retry invalid credentials or quota failures against another provider.
  Future<List<PrayerDay>> prayerForDates(City city, Set<DateTime> dates) async {
    if (dates.isEmpty) return [];
    final first = dates.first;
    if (dates.any((d) => !allowsDate(d) || d.year != first.year || d.month != first.month)) {
      throw RangeError('Pilih tanggal dalam satu bulan yang diizinkan.');
    }
    final past = first.year < today.year;
    final rows = <DateTime, PrayerDay>{};
    try {
      for (final row in await getMonthlyPrayer(city.id, first.year, first.month)) {
        if (dates.contains(row.date)) rows[row.date] = row;
      }
    } on _ScheduleError {
      if (!past) rethrow;
    }
    if (past && dates.any((d) => !_complete(rows[d]))) {
      try {
        for (final row in await _history(city, first.year, first.month)) {
          if (dates.contains(row.date) && !_complete(rows[row.date])) rows[row.date] = row;
        }
      } on Exception {
        if (rows.isEmpty) rethrow;
      }
    }
    return rows.values.toList();
  }

  Future<List<PrayerDay>> _imsakiyah(City city, Set<DateTime> wanted) async {
    final region = await _region(city, 'imsakiyah');
    if (region == null) return [];
    final (province, name) = region;
    final uri = Uri.https('equran.id', '/api/v2/imsakiyah',
        {'provinsi': province, 'kabkota': name});
    final json = await _get(uri);
    final data = json is Map ? json['data'] : null;
    if (data is! Map || data['imsakiyah'] is! List ||
        _location('${data['provinsi']}') != _location(province) ||
        _location('${data['kabkota']}') != _location(name)) return [];
    final results = <PrayerDay>[];
    for (final row in (data['imsakiyah'] as List).whereType<Map<String, dynamic>>()) {
      try {
        final day = PrayerDay.fromJson({
          ...row, 'date': row['tanggal_masehi'],
          'maghrib': row['maghrib'] ?? row['magrib'],
        });
        if (wanted.contains(day.date) && _complete(day)) results.add(day);
      } on FormatException {
        // Ignore a malformed row without dropping the valid days.
        continue;
      }
    }
    return results;
  }

  Future<RamadanSchedule> getRamadanSchedule(City city, List<HijriDay> days) async {
    if (!hasApiKey) throw StateError('Isi API_INDONESIA_KEY di .env.agamaku.');
    final dates = days.where((d) => allowsDate(d.gregorianDate) && d.hijriMonth == 9 &&
        (!ramadanYears.containsKey(d.gregorianDate.year) ||
            ramadanYears[d.gregorianDate.year] == d.hijriYear))
        .map((d) => d.gregorianDate).toSet();
    final times = <DateTime, PrayerDay>{};
    final supplemental = <DateTime>{};
    final months = dates.map((d) => (d.year, d.month)).toSet();
    String? warning;
    for (final (year, month) in months) {
      try {
        final rows = await prayerForDates(city,
            dates.where((d) => d.year == year && d.month == month).toSet());
        for (final row in rows) {
          if (dates.contains(row.date)) times[row.date] = row;
          if (row.fromEquran) supplemental.add(row.date);
        }
      } on _ScheduleError {
        warning = 'API Indonesia tidak menyediakan periode yang diminta.';
      }
    }
    final missing = dates.where((d) => !_complete(times[d]) &&
        (d.year == 2026 || d.year == 2027)).toSet();
    if (missing.isNotEmpty) {
      for (final d in missing) {
        _prayerCache.remove('${city.id}-${d.year}-${d.month}');
      }
      try {
        for (final row in await _imsakiyah(city, missing)) {
          times[row.date] = row;
          supplemental.add(row.date);
        }
      } on Exception {
        warning = 'Jadwal tambahan EQuran tidak dapat dimuat. Coba lagi.';
      }
      if (missing.every((d) => _complete(times[d]))) {
        warning = null;
      } else {
        warning ??= 'Sebagian jadwal belum tersedia untuk kota dan tahun ini.';
      }
    }
    return RamadanSchedule(times, supplemental, warning);
  }

  void dispose() => _client.close();
}
