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
      if (request.url.path.endsWith('/today')) {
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
    final api = IslamicApi(client: client);
    addTearDown(api.dispose);

    await tester.pumpWidget(MaterialApp(home: Scaffold(body: HomeScreen(api: api))));
    await tester.pumpAndSettle();

    expect(find.text('1 Rajab 1448 H'), findsOneWidget);
    expect(find.text('Memuat tanggal Hijriah...'), findsNothing);
  });
}
