import 'dart:convert';

import 'package:agamakuebod/main.dart';
import 'package:agamakuebod/services/islamic_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const city = City(id: '3273', name: 'KOTA BANDUNG', province: 'JAWA BARAT');

http.Response ok(Object data) => http.Response(jsonEncode({'data': data}), 200);

HijriDay day(int year, int month, int date, int n) => HijriDay(
  gregorianDate: DateTime(year, month, date),
  hijriDay: n, hijriMonth: 9, hijriYear: ramadanYears[year]!, weekday: '',
);

Map<String, String> times(String date) => {
  'date': date, 'imsyak': '04:20', 'shubuh': '04:30', 'maghrib': '18:10',
};

void main() {
  test('Ramadan 2026 uses the two keyed months and excludes other dates', () async {
    final months = <String>[];
    final api = IslamicApi(clock: () => DateTime(2026, 12, 16), apiKey: 'test', client: MockClient((request) async {
      expect(request.url.host, 'use.apiindonesia.id');
      expect(request.headers['x-api-key'], 'test');
      final q = request.url.queryParameters;
      expect(q['kabupaten_id'], city.id);
      expect(q['tahun'], '2026');
      months.add(q['bulan']!);
      return ok(q['bulan'] == '2'
          ? [times('2026-02-28'), times('2026-02-01')]
          : [times('2026-03-01')]);
    }));
    addTearDown(api.dispose);
    final result = await api.getRamadanSchedule(city, [
      day(2026, 2, 28, 10), day(2026, 3, 1, 11),
    ]);
    expect(months, ['2', '3']);
    expect(result.times.keys, unorderedEquals([DateTime(2026, 2, 28), DateTime(2026, 3, 1)]));
    expect(result.equranDates, isEmpty);
    expect(result.warning, isNull);
  });

  test('EQuran fills only missing dates for the selected city without the key', () async {
    final api = IslamicApi(clock: () => DateTime(2026, 12, 16), apiKey: 'test', client: MockClient((request) async {
      final url = request.url;
      if (url.host == 'use.apiindonesia.id') {
        expect(request.headers['x-api-key'], 'test');
        return ok([times('2027-02-08')]);
      }
      expect(url.host, 'equran.id');
      expect(request.headers.containsKey('x-api-key'), isFalse);
      if (url.path.endsWith('/provinsi')) return ok(['Jawa Barat']);
      if (url.path.endsWith('/kabkota')) return ok(['Kab. Bandung', 'Kota Bandung']);
      expect(url.path, '/api/v2/imsakiyah');
      expect(url.queryParameters, {'provinsi': 'Jawa Barat', 'kabkota': 'Kota Bandung'});
      return ok({
        'provinsi': 'Jawa Barat', 'kabkota': 'Kota Bandung',
        'imsakiyah': [
          for (final date in ['2027-02-08', '2027-02-09', '2026-02-10', 'invalid'])
            {'tanggal_masehi': date, 'imsak': '04:15', 'subuh': '04:25', 'maghrib': '18:11'}
        ],
      });
    }));
    addTearDown(api.dispose);
    final result = await api.getRamadanSchedule(city, [
      day(2027, 2, 8, 1), day(2027, 2, 9, 2), day(2027, 2, 10, 3),
    ]);
    expect(result.times[DateTime(2027, 2, 8)]!.imsak, '04:20');
    expect(result.times[DateTime(2027, 2, 9)]!.imsak, '04:15');
    expect(result.equranDates.single, DateTime(2027, 2, 9));
    expect(result.times.length, 2);
    expect(result.warning, isNotNull);
  });

  test('a rejected key never triggers a public request', () async {
    var calls = 0;
    final api = IslamicApi(clock: () => DateTime(2026, 12, 16), apiKey: 'invalid', client: MockClient((request) async {
      calls++;
      return http.Response('{}', 401);
    }));
    addTearDown(api.dispose);
    await expectLater(api.getRamadanSchedule(city, [day(2027, 2, 8, 1)]),
        throwsA(predicate<Object>((e) => e.toString().contains('401'))));
    expect(calls, 1);
  });

  testWidgets('switching Ramadan shortcuts changes MABIMS and schedule years', (tester) async {
    final api = IslamicApi(clock: () => DateTime(2026, 12, 16), apiKey: 'test', client: MockClient((request) async {
      final url = request.url;
      if (url.host == 'api.mabims.dev') {
        if (url.path.endsWith('/convert')) {
          expect(url.queryParameters['date'], '2027-12-31');
          return http.Response('{"output":{"year":1449,"month":8,"day":2}}', 200);
        }
        if (url.path.endsWith('/today')) {
          return http.Response('{"output":{"year":1448,"month":9,"day":1}}', 200);
        }
        expect(url.queryParameters['month'], '9');
        final h = url.queryParameters['year'];
        return http.Response(jsonEncode({'items': [
          {'hijri': '$h-09-01','gregorian': h == '1447' ? '2026-02-19' : '2027-02-08'}
        ]}), 200);
      }
      if (url.path.endsWith('/list-kota')) {
        return ok([{'regency_id': city.id, 'regency_name': city.name, 'province_name': city.province}]);
      }
      return ok([times(url.queryParameters['tahun'] == '2026' ? '2026-02-19' : '2027-02-08')]);
    }));
    addTearDown(api.dispose);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: FastingScreen(api: api))));
    await tester.pumpAndSettle();
    for (final period in [2026, 2027, 2026]) {
      final h = ramadanYears[period]!;
      await tester.tap(find.text('$period · $h H'));
      await tester.pumpAndSettle();
      expect(find.text('Ramadan $h H'), findsOneWidget);
      expect(find.text(period == 2026 ? '19 Februari 2026' : '8 Februari 2027'), findsOneWidget);
      expect(find.text('18:10'), findsOneWidget);
      final arrow = tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.chevron_right_rounded));
      expect(arrow.onPressed == null, period == 2027);
    }
  });
}
