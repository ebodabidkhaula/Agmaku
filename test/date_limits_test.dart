import 'dart:convert';

import 'package:agamakuebod/services/islamic_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('new year advances the limit and rejects out-of-range dates before HTTP', () async {
    var now = DateTime(2026, 12, 31);
    var calls = 0;
    final api = IslamicApi(clock: () => now, apiKey: 'test', client: MockClient((request) async {
      calls++;
      return http.Response('{"data":[]}', 200);
    }));
    addTearDown(api.dispose);
    expect(api.lastDate, DateTime(2027, 12, 31));
    expect(api.allowsDate(DateTime(1945)), isTrue);
    expect(api.allowsDate(DateTime(2025, 7, 1)), isTrue);
    expect(api.allowsDate(DateTime(2027, 12, 31, 23, 59)), isTrue);
    await expectLater(api.getMonthlyPrayer('3273', 2028, 1), throwsA(isA<RangeError>()));
    await expectLater(api.getHijriForDate(DateTime(2028)), throwsA(isA<RangeError>()));
    await expectLater(api.getMonthlyPrayer('3273', 1944, 12), throwsA(isA<RangeError>()));
    expect(calls, 0);
    now = DateTime(2027);
    expect(api.lastDate, DateTime(2028, 12, 31));
    await api.getMonthlyPrayer('3273', 2028, 1);
    expect(calls, 1);
  });

  test('last Hijri month stops at December 31 and excludes a later Ramadan', () async {
    var conversions = 0;
    var months = 0;
    final api = IslamicApi(clock: () => DateTime(2026, 2, 1), client: MockClient((request) async {
      final url = request.url;
      if (url.path.endsWith('/convert')) {
        conversions++;
        expect(url.queryParameters['date'], '2027-12-31');
        return http.Response('{"output":{"year":1449,"month":8,"day":2}}', 200);
      }
      months++;
      return http.Response(jsonEncode({'items': [
        {'gregorian': '2027-12-31', 'hijri': '1449-08-02'},
        {'gregorian': '2028-01-01', 'hijri': '1449-08-03'},
      ]}), 200);
    }));
    addTearDown(api.dispose);
    final limit = await api.hijriLimit();
    expect(limit.lastRamadan, 1448);
    expect(limit.monthsIn(1449), 8);
    expect(limit.monthsIn(1440), 12);
    expect(limit.allows(1446, 9), isTrue);
    expect(const HijriLimit(1449, 9).lastRamadan, 1449);
    expect((await api.getHijriMonth(1449, 8)).single.gregorianDate, DateTime(2027, 12, 31));
    await expectLater(api.getHijriMonth(1449, 9), throwsA(isA<RangeError>()));
    await expectLater(api.getHijriMonth(1450, 1), throwsA(isA<RangeError>()));
    expect(conversions, 1);
    expect(months, 1);
  });

  test('past schedule uses the requested period and never sends the key to EQuran', () async {
    const city = City(id: '3273', name: 'KOTA BANDUNG', province: 'JAWA BARAT');
    final api = IslamicApi(clock: () => DateTime(2026), apiKey: 'test',
        client: MockClient((request) async {
      final url = request.url;
      http.Response reply(Object data) => http.Response(jsonEncode({'data': data}), 200);
      if (url.host == 'use.apiindonesia.id') {
        expect(request.headers['x-api-key'], 'test');
        return reply([]);
      }
      expect(url.host, 'equran.id');
      expect(request.headers.containsKey('x-api-key'), isFalse);
      if (url.path.endsWith('/provinsi')) return reply(['Jawa Barat']);
      if (url.path.endsWith('/kabkota')) return reply(['Kota Bandung']);
      expect(url.path, '/api/v2/shalat');
      expect(url.queryParameters['bulan'], '3');
      expect(url.queryParameters['tahun'], '2025');
      return reply({
        'provinsi': 'Jawa Barat', 'kabkota': 'Kota Bandung', 'tahun': 2025, 'bulan': 3,
        'jadwal': [
          {'tanggal': 1, 'imsak': '04:26', 'subuh': '04:36', 'maghrib': '18:15'},
          {'tanggal': 2, 'tanggal_lengkap': '2026-03-02', 'imsak': '04:25',
           'subuh': '04:35', 'maghrib': '18:14'},
        ],
      });
    }));
    addTearDown(api.dispose);
    final rows = await api.prayerForDates(city, {DateTime(2025, 3, 1), DateTime(2025, 3, 2)});
    expect(rows.single.date, DateTime(2025, 3, 1));
    expect(rows.single.fromEquran, isTrue);
    final result = await api.getRamadanSchedule(city, [
      HijriDay(gregorianDate: DateTime(2025, 3, 1), hijriYear: 1446,
          hijriMonth: 9, hijriDay: 1, weekday: 'Sabtu'),
    ]);
    expect(result.times.values.single.maghrib, '18:15');
    expect(result.equranDates.single, DateTime(2025, 3, 1));
  });
}
