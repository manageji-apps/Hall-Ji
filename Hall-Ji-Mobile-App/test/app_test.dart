import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hall_ji/core/app_state.dart';
import 'package:hall_ji/core/db.dart';
import 'package:hall_ji/core/report_data.dart';
import 'package:hall_ji/core/store.dart';
import 'package:hall_ji/core/util.dart';
import 'package:hall_ji/screens/dashboard.dart';
import 'package:hall_ji/screens/forms.dart';
import 'package:hall_ji/screens/notifications_screen.dart';
import 'package:hall_ji/screens/reports_screen.dart';
import 'package:hall_ji/ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

final ids = <String, String>{};
final samples = <String, Map<String, dynamic>>{
    tHall: {"name": "Grand Hall", "capacity": 500, "acType": "AC", "rooms": 6, "morningRate": 40000, "eveningRate": 50000, "fullRate": 80000, "status": "Active"},
    tEnquiry: {"customer": "Suresh Rao", "mobile": "9555555591", "function": "Wedding", "dateWanted": "2030-02-14", "session": "Full day", "guests": 400, "status": "New"},
    tBooking: {"no": "HAL-2026-0001", "customer": "Suresh Rao", "mobile": "9555555591", "function": "Wedding", "date": "2030-02-14", "session": "Full day", "hallName": "Grand Hall", "guests": 400, "hallRent": 80000, "services": 0, "total": 80000, "paid": 0, "balance": 80000, "status": "Tentative", "holdUntil": "2030-01-20"},
    tService: {"bookingName": "HAL-2026-0001 - Suresh Rao", "kind": "Catering", "vendor": "Sri Caterers", "description": "Veg meals", "amount": 120000},
    tPayment: {"no": "RCT-2026-0001", "bookingName": "HAL-2026-0001 - Suresh Rao", "kind": "Advance", "amount": 20000, "mode": "UPI", "date": "2026-11-25"},
};

Future<void> show(WidgetTester t, Widget w, {Size size = const Size(420, 900)}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  await t.runAsync(() async {
    await t.pumpWidget(MaterialApp(theme: buildTheme(Brightness.light), builder: (c, child) => SkyBackground(child: child!), home: KeyedSubtree(key: UniqueKey(), child: w)));
    for (var i = 0; i < 3; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await t.pump(const Duration(milliseconds: 100));
    }
  });
  await t.pump(const Duration(milliseconds: 300));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final dir = await Directory.systemTemp.createTemp('ji_test');
    await databaseFactory.setDatabasesPath(dir.path);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (call) async => dir.path);
    final a = AppState.instance;
    a.session = {'mobile': '9000000001', 'name': 'Admin One', 'role': 'admin', 'status': 'approved', 'orgId': 'org1', 'local': true};
    a.org = {'id': 'org1', 'name': 'Grace Org', 'code': 'ABCDEFGH'};
    final u = await Store.save(tUnit, data: {'name': 'Main branch'});
    ids[tUnit] = u.id;
    for (final e in samples.entries) {
      final d = {...e.value};
      if (specs[e.key]!.field('unitId') != null) d['unitId'] = u.id;
      ids[e.key] = (await Store.save(e.key, data: d)).id;
    }
  });

  testWidgets('dashboard on a phone and on a wide window', (t) async {
    await show(t, Scaffold(body: DashboardBody(open: (_) {})));
    expect(find.text('At a Glance'), findsOneWidget);
    await show(t, Scaffold(body: DashboardBody(open: (_) {}, showTools: false)), size: const Size(1280, 800));
    expect(find.text('At a Glance'), findsOneWidget);
  });

  testWidgets('every list, detail and form renders', (t) async {
    for (final spec in specs.values) {
      await show(t, EntityListScreen(spec: spec));
      expect(find.byType(RecordRow), findsWidgets, reason: spec.plural);
      await show(t, EntityDetailScreen(id: ids[spec.type]!, spec: spec));
      expect(find.text(spec.title), findsWidgets, reason: spec.title);
      await show(t, EntityEditScreen(spec: spec, id: ids[spec.type]));
      expect(find.byType(TextFormField), findsWidgets, reason: spec.title);
    }
  });

  testWidgets('alerts and reports', (t) async {
    await show(t, const NotificationsScreen());
    await show(t, const ReportsScreen());
    for (final n in reportNames) {
      final r = await t.runAsync(() => buildReport(n, DateRange(DateTime(2000), DateTime(2100))));
      expect(r!.headers, isNotEmpty, reason: n);
    }
  });

  test('hall: session clash, hold expiry and balance', () async {
    final h = await Store.save(tHall, data: {'name': 'Test Hall', 'capacity': 100, 'fullRate': 1000, 'morningRate': 500, 'eveningRate': 600, 'status': 'Active'});
    final a = await bookingBefore({'customer': 'A', 'mobile': '9555555591', 'hallId': h.id, 'date': '2031-03-01', 'session': 'Morning', 'status': 'Confirmed', 'discount': 100}, null);
    expect(a!['hallRent'], 500);
    expect(a['total'], 400);
    final b = await Store.save(tBooking, data: a);
    expect(await bookingBefore({'customer': 'B', 'mobile': '9555555592', 'hallId': h.id, 'date': '2031-03-01', 'session': 'Full day', 'status': 'Confirmed'}, null), isNull);
    expect(await bookingBefore({'customer': 'C', 'mobile': '9555555593', 'hallId': h.id, 'date': '2031-03-01', 'session': 'Evening', 'status': 'Confirmed'}, null), isNotNull);
    expect(await bookingBefore({'customer': 'D', 'mobile': '9555555594', 'hallId': h.id, 'date': '2031-03-02', 'guests': 500, 'status': 'Confirmed'}, null), isNull);
    final p = await payBefore({'bookingId': b.id, 'amount': 150, 'kind': 'Advance'}, null);
    await Store.save(tPayment, data: p!);
    expect(num_((await Store.get(b.id))!, 'balance'), 250);
    final old = await Store.save(tBooking, data: {'customer': 'E', 'mobile': '9555555595', 'hallId': h.id, 'date': '2031-04-01', 'session': 'Full day', 'status': 'Tentative', 'holdUntil': '2020-01-01', 'hallRent': 1000});
    expect(bookingAlert(old), 3);
    expect(await bookingBefore({'customer': 'F', 'mobile': '9555555596', 'hallId': h.id, 'date': '2031-04-01', 'session': 'Full day', 'status': 'Confirmed'}, null), isNotNull);
  });
}
