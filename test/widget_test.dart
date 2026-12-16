import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:agamakuebod/main.dart';
import 'package:agamakuebod/services/islamic_api.dart';

void main() {
  testWidgets('tanggal Hijriah tetap tampil saat API jadwal salat gagal', (tester) async {
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/convert')) {
        return http.Response(
          jsonEncode({
            'output': {
              'day': 1,
              'month': 7,
              'month_name': 'Rajab',
              'year': 1448,
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('{"message":"Unauthorized"}', 401);
    });
    final api = IslamicApi(client: client, apiKey: 'test-key');
    addTearDown(api.dispose);

    await tester.pumpWidget(MaterialApp(home: Scaffold(body: HomeScreen(api: api))));
    await tester.pumpAndSettle();

    expect(find.text('1 Rajab 1448 H'), findsOneWidget);
    expect(find.text('Memuat tanggal Hijriah...'), findsNothing);
  });

  test('tanpa key tidak ada permintaan kota atau jadwal', () async {
    var calls = 0;
    final api = IslamicApi(clock: () => DateTime(2026, 12, 16), apiKey: '  ', client: MockClient((request) async {
      calls++;
      return http.Response('{}', 200);
    }));
    addTearDown(api.dispose);
    await expectLater(api.getCities(), throwsStateError);
    await expectLater(api.getMonthlyPrayer('3273', 2027, 2), throwsStateError);
    expect(calls, 0);
  });

  test('kota memakai header key dan hasilnya disimpan di memori', () async {
    var calls = 0;
    final api = IslamicApi(clock: () => DateTime(2026, 12, 16), apiKey: ' test-key ', client: MockClient((request) async {
      calls++;
      expect(request.url.toString(), 'https://use.apiindonesia.id/api/v1/sholat/list-kota');
      expect(request.headers['x-api-key'], 'test-key');
      return http.Response(jsonEncode({'data': [
        {'regency_id': '3273', 'regency_name': 'KOTA BANDUNG'}
      ]}), 200);
    }));
    addTearDown(api.dispose);
    expect((await api.getCities()).single.id, '3273');
    expect((await api.getCities()).single.name, 'KOTA BANDUNG');
    expect(calls, 1);
  });

  test('API key dikirim hanya ke API Indonesia, kalender tetap publik', () async {
    final api = IslamicApi(clock: () => DateTime(2026, 12, 16), apiKey: 'dummy-test-key', client: MockClient((request) async {
      if (request.url.host == 'api.mabims.dev') {
        expect(request.headers.containsKey('x-api-key'), isFalse);
        expect(request.url.queryParameters['date'], '2027-02-08');
        return http.Response(jsonEncode({'output': {
          'day': 1, 'month': 9, 'month_name': 'Ramadan', 'year': 1448,
        }}), 200);
      }
      expect(request.url.host, 'use.apiindonesia.id');
      expect(request.headers['x-api-key'], 'dummy-test-key');
      expect(request.url.queryParameters, {
        'kabupaten_id': '3273', 'tahun': '2027', 'bulan': '2',
      });
      return http.Response(jsonEncode({'data': [
        {'date': '2027-02-08', 'imsyak': '04:32', 'shubuh': '04:42', 'ashr': '15:10'}
      ]}), 200);
    }));
    addTearDown(api.dispose);
    final rows = await api.getMonthlyPrayer('3273', 2027, 2);
    expect(rows.single.subuh, '04:42');
    expect(rows.single.ashar, '15:10');
    expect((await api.getHijriForDate(DateTime(2027, 2, 8))).month, 9);
  });

  test('tanggal invalid tidak diganti dengan tanggal hari ini', () {
    expect(() => PrayerDay.fromJson({'date': '2027-02-30'}), throwsFormatException);
    expect(() => HijriDay.fromJson({'gregorian': 'invalid', 'hijri': '1448-09-01'}), throwsFormatException);
  });

  test('kalender mengikuti bulan dan tahun pilihan serta sumbernya', () async {
    final api = IslamicApi(clock: () => DateTime(2026, 12, 16), apiKey: '', client: MockClient((request) async {
      if (request.url.path.endsWith('/convert')) {
        expect(request.url.queryParameters['date'], '2027-12-31');
        return http.Response('{"output":{"year":1449,"month":8,"day":2}}', 200);
      }
      expect(request.url.queryParameters, {'year': '1448', 'month': '9', 'calendar': 'hijri', 'retro': 'true'});
      return http.Response(jsonEncode({'items': [
        {'gregorian': '2027-03-01', 'hijri': '1448-09-22', 'weekday': 'Senin', 'source': 'mabims-computed'},
        {'gregorian': '2027-02-08', 'hijri': '1448-09-01', 'weekday': 'Senin', 'source': 'mabims'},
        {'gregorian': '2026-02-18', 'hijri': '1447-09-01'}
      ]}), 200);
    }));
    addTearDown(api.dispose);
    final days = await api.getHijriMonth(1448, 9);
    expect(days.length, 2);
    expect(days.first.gregorianDate, DateTime(2027, 2, 8));
    expect(days.last.source, 'mabims-computed');
  });
}
