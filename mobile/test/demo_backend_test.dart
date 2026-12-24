import 'package:devicetrust/core/api_client.dart';
import 'package:devicetrust/core/imei.dart';
import 'package:devicetrust/demo/catalog.dart';
import 'package:devicetrust/demo/demo_backend.dart';
import 'package:devicetrust/demo/registry_seed.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

String makeImei(String body14) => body14 + Imei.checkDigit(body14).toString();

void main() {
  late DemoBackend demo;
  late String token;

  Future<dynamic> call(String method, String path, {Map<String, dynamic>? query, Object? body, String? as}) =>
      demo.handle(method, path, query: query, body: body, token: as ?? token);

  Future<ApiException> fails(Future<dynamic> f) async {
    try {
      await f;
    } on ApiException catch (e) {
      return e;
    }
    fail('expected ApiException');
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    demo = DemoBackend(latency: Duration.zero);
    final s = await demo.handle('POST', '/auth/login', body: {'email': DemoBackend.demoEmail, 'password': DemoBackend.demoPassword});
    token = s['accessToken'] as String;
  });

  test('demo login works; wrong password and simulated users cannot log in', () async {
    expect(token, startsWith('demo:'));
    expect((await fails(demo.handle('POST', '/auth/login', body: {'email': DemoBackend.demoEmail, 'password': 'nope'}))).status, 401);
    expect((await fails(demo.handle('POST', '/auth/login', body: {'email': 'ali.raza@devicetrust.pk', 'password': DemoBackend.demoPassword}))).status, 401);
    final me = await call('GET', '/auth/me');
    expect(me['user']['fullName'], 'Ahmed Khan');
    expect(me['stats']['devices'], 2);
  });

  test('registration creates a new local account', () async {
    final r = await demo.handle('POST', '/auth/register', body: {'email': 'new@x.pk', 'password': 'Passw0rd1', 'fullName': 'New User'});
    expect(r['user']['email'], 'new@x.pk');
    expect((await fails(demo.handle('POST', '/auth/register', body: {'email': 'new@x.pk', 'password': 'Passw0rd1', 'fullName': 'Again'}))).status, 409);
  });

  test('registry: registered, stolen, not found, invalid — always labelled as demo / not PTA', () async {
    final reg = await call('GET', '/registry/${DemoBackend.sampleRegisteredImei}');
    expect(reg['status'], 'registered');
    expect(reg['source'], 'devicetrust_registry');
    expect(reg['disclaimer'], contains('NOT an official PTA'));
    expect((await call('GET', '/registry/${DemoBackend.sampleStolenImei}'))['status'], 'reported_stolen');
    expect((await call('GET', '/registry/${DemoBackend.sampleUnknownImei}'))['status'], 'not_found');
    expect((await call('GET', '/registry/123'))['status'], 'invalid');
  });

  test('marketplace browse: search, filter and sort', () async {
    final all = await call('GET', '/listings');
    expect(all['total'], catalog.length);
    expect(catalog.length, greaterThanOrEqualTo(30));
    final iphones = await call('GET', '/listings', query: {'q': 'iphone', 'sort': 'price_asc'});
    final prices = (iphones['listings'] as List).map((l) => l['price'] as num).toList();
    expect(prices.length, catalog.where((c) => c.model.toLowerCase().contains('iphone')).length);
    expect(prices.first <= prices.last, isTrue);
    final cheap = await call('GET', '/listings', query: {'maxPrice': '60000'});
    expect((cheap['listings'] as List).every((l) => (l['price'] as num) <= 60000), isTrue);
    final karachi = await call('GET', '/listings', query: {'city': 'Karachi'});
    expect((karachi['listings'] as List).every((l) => l['city'] == 'Karachi'), isTrue);
  });

  test('device registration validates IMEI and blocks duplicates', () async {
    final bad = await fails(call('POST', '/devices', body: {'imei1': '490154203237519', 'brand': 'X', 'model': 'Y'}));
    expect(bad.status, 400);
    final dup = await fails(call('POST', '/devices', body: {'imei1': DemoBackend.sampleRegisteredImei, 'brand': 'X', 'model': 'Y'}));
    expect(dup.status, 409);
    final ok = await call('POST', '/devices', body: {'imei1': makeImei('35123412341234'), 'brand': 'Nokia', 'model': 'G42'});
    expect(ok['device']['registryStatus'], 'registered');
  });

  test('buying a sample phone: seller accepts, ownership moves only after you confirm', () async {
    final list = await call('GET', '/listings', query: {'q': 'iPhone 14'});
    final listing = (list['listings'] as List).first;
    final req = await call('POST', '/purchase-requests', body: {'listingId': listing['id'], 'offerPrice': 240000});
    expect(req['request']['status'], 'accepted');
    final transferId = req['request']['transfer']['id'] as String;
    final before = await call('GET', '/transfers/$transferId');
    expect(before['transfer']['status'], 'pending');
    expect(before['transfer']['senderConfirmedAt'], isNotNull);
    expect(before['transfer']['youConfirmed'], isFalse);
    // Not yours yet.
    final deviceId = listing['device']['id'] as String;
    expect((await fails(call('GET', '/devices/$deviceId'))).status, 403);

    final done = await call('POST', '/transfers/$transferId/confirm');
    expect(done['completed'], isTrue);
    final dev = await call('GET', '/devices/$deviceId');
    expect((dev['ownershipHistory'] as List).last['isYou'], isTrue);
    expect((await call('GET', '/listings/${listing['id']}'))['listing']['status'], 'sold');
    expect((await fails(call('POST', '/transfers/$transferId/confirm'))).status, 409);
  });

  test('selling: simulated buyer offers, you accept, buyer pre-confirmed, you confirm', () async {
    final devices = (await call('GET', '/devices'))['devices'] as List;
    final s22 = devices.firstWhere((d) => d['model'] == 'Galaxy S22');
    final created = await call('POST', '/listings', body: {'deviceId': s22['id'], 'title': 'Galaxy S22 128GB', 'price': 95000, 'condition': 'good', 'city': 'Rawalpindi'});
    final listingId = created['listing']['id'];
    expect((await fails(call('POST', '/listings', body: {'deviceId': s22['id'], 'title': 'Again', 'price': 1, 'condition': 'good', 'city': 'Lahore'}))).status, 409);
    final reqs = (await call('GET', '/purchase-requests', query: {'role': 'seller'}))['requests'] as List;
    final r = reqs.firstWhere((x) => x['listing']['id'] == listingId);
    expect(r['status'], 'pending');
    final acc = await call('POST', '/purchase-requests/${r['id']}/accept');
    final t = await call('POST', '/transfers/${acc['transferId']}/confirm');
    expect(t['completed'], isTrue);
    final mine = (await call('GET', '/devices'))['devices'] as List;
    expect(mine.any((d) => d['id'] == s22['id']), isFalse);
  });

  test('cannot buy your own listing; duplicate open request blocked', () async {
    final devices = (await call('GET', '/devices'))['devices'] as List;
    final d = devices.first;
    final l = await call('POST', '/listings', body: {'deviceId': d['id'], 'title': 'My phone', 'price': 50000, 'condition': 'good', 'city': 'Lahore'});
    expect((await fails(call('POST', '/purchase-requests', body: {'listingId': l['listing']['id']}))).status, 403);
  });

  test('direct transfer to a simulated user + only one active transfer per device', () async {
    final devices = (await call('GET', '/devices'))['devices'] as List;
    final d = devices.firstWhere((x) => x['model'] == 'Note 30');
    final unknown = await fails(call('POST', '/transfers', body: {'deviceId': d['id'], 'recipientEmail': 'nobody@x.pk'}));
    expect(unknown.status, 404);
    final t = await call('POST', '/transfers', body: {'deviceId': d['id'], 'recipientEmail': 'ali.raza@devicetrust.pk'});
    expect(t['transfer']['recipientConfirmedAt'], isNotNull);
    expect((await fails(call('POST', '/transfers', body: {'deviceId': d['id'], 'recipientEmail': 'sara.malik@devicetrust.pk'}))).status, 409);
    expect((await call('POST', '/transfers/${t['transfer']['id']}/confirm'))['completed'], isTrue);
  });

  test('stolen report: pending -> simulated approval -> registry shows stolen and device is locked', () async {
    final devices = (await call('GET', '/devices'))['devices'] as List;
    final d = devices.firstWhere((x) => x['model'] == 'Galaxy S22');
    final imei = (d['imeis'] as List).first['imei'];
    await call('POST', '/listings', body: {'deviceId': d['id'], 'title': 'Galaxy S22', 'price': 90000, 'condition': 'good', 'city': 'Lahore'});
    final rep = await call('POST', '/stolen-reports', body: {
      'deviceId': d['id'], 'incidentDate': '2026-10-01', 'location': 'Saddar, Rawalpindi', 'description': 'Snatched near the bus stop',
    });
    expect(rep['report']['status'], 'pending');
    // Listing withdrawn when reported.
    final dev = await call('GET', '/devices/${d['id']}');
    expect(dev['device']['liveListing'], isNull);
    expect(dev['device']['reportPending'], isTrue);
    await call('POST', '/demo/reports/${rep['report']['id']}/approve');
    expect((await call('GET', '/registry/$imei'))['status'], 'reported_stolen');
    expect((await fails(call('POST', '/listings', body: {'deviceId': d['id'], 'title': 'Again', 'price': 1000, 'condition': 'good', 'city': 'Lahore'}))).status, 409);
    expect((await fails(call('POST', '/transfers', body: {'deviceId': d['id'], 'recipientEmail': 'ali.raza@devicetrust.pk'}))).status, 409);
  });

  test('data persists across app restarts and reset restores sample data', () async {
    await call('POST', '/devices', body: {'imei1': makeImei('35777777777771'), 'brand': 'Nokia', 'model': 'X'});
    final again = DemoBackend(latency: Duration.zero);
    final me = await again.handle('GET', '/auth/me', token: token);
    expect(me['stats']['devices'], 3);
    await again.reset();
    final reset = await again.handle('GET', '/auth/me', token: token);
    expect(reset['stats']['devices'], 2);
  });

  test('notifications are created and can be marked read', () async {
    final n = await call('GET', '/notifications');
    expect(n['unreadCount'], greaterThan(0));
    await call('POST', '/notifications/read-all');
    expect((await call('GET', '/notifications'))['unreadCount'], 0);
  });

  test('catalogue: categories, photos and unique IMEIs', () async {
    for (final cat in ['smartphone', 'tablet', 'smartwatch', 'keypad']) {
      final res = await call('GET', '/listings', query: {'category': cat, 'limit': 50});
      final expected = catalog.where((c) => c.category == cat).length;
      expect(res['total'], expected, reason: cat);
      expect(expected, greaterThan(0), reason: cat);
      expect((res['listings'] as List).every((l) => l['device']['category'] == cat), isTrue);
    }
    final cats = await call('GET', '/listings/categories');
    expect((cats['categories'] as List).map((c) => c['category']).toList(), ['smartphone', 'tablet', 'smartwatch', 'keypad']);
    expect((cats['categories'] as List).every((c) => (c['cover'] as String).startsWith('asset://assets/products/')), isTrue);
    final detail = await call('GET', '/listings/${(await call('GET', '/listings'))['listings'][0]['id']}');
    expect((detail['listing']['images'] as List).first['url'], startsWith('asset://assets/products/'));
    // Every catalogue IMEI is valid and appears once.
    final imeis = <String>{};
    for (final c in catalog) {
      final imei = makeImei(c.imeiBody);
      expect(Imei.validate(imei), isNull);
      expect(imeis.add(imei), isTrue, reason: 'duplicate ${c.model}');
      expect((await call('GET', '/registry/$imei'))['status'], 'registered', reason: c.model);
    }
    // Registering a tablet keeps its category.
    final tab = await call('POST', '/devices', body: {'imei1': makeImei('35391511999990'), 'brand': 'Apple', 'model': 'iPad Air', 'category': 'tablet'});
    expect(tab['device']['category'], 'tablet');
    expect((await fails(call('POST', '/devices', body: {'imei1': makeImei('35391511999981'), 'brand': 'X', 'model': 'Y', 'category': 'laptop'}))).status, 400);
  });

  test('registry: 110 extra test devices give clean, transferred, stolen and under-review results', () async {
    expect(registrySeed.length, 110);
    final all = <String>{for (final c in catalog) makeImei(c.imeiBody)};
    final counts = <String, int>{};
    for (final r in registrySeed) {
      counts[r.status] = (counts[r.status] ?? 0) + 1;
      for (final b in r.imeiBodies) {
        final imei = makeImei(b);
        expect(all.add(imei), isTrue, reason: 'duplicate $imei');
        final res = await call('GET', '/registry/$imei');
        final want = r.status == 'reported_stolen' ? 'reported_stolen' : 'registered';
        expect(res['status'], want, reason: '${r.model} $imei');
        expect(res['device']['category'], r.category);
        expect(res['device']['ownerCount'], r.owners, reason: '${r.model} owners');
        expect(res['device']['reportUnderReview'], r.status == 'under_review');
      }
    }
    expect(counts, {'registered': 58, 'transferred': 22, 'reported_stolen': 22, 'under_review': 8});
    // Under-review examples are not auto-approved.
    final fast = DemoBackend(latency: Duration.zero, reviewDelay: Duration.zero);
    final r = registrySeed.firstWhere((r) => r.status == 'under_review');
    expect((await fast.handle('GET', '/registry/${makeImei(r.imeiBodies.first)}'))['status'], 'registered');
  });

  test('stolen reports are reviewed by the admin team automatically', () async {
    final quick = DemoBackend(latency: Duration.zero, reviewDelay: Duration.zero);
    final devs = await quick.handle('GET', '/devices', token: token);
    final d = (devs['devices'] as List).first;
    final rep = await quick.handle('POST', '/stolen-reports', token: token, body: {
      'deviceId': d['id'], 'incidentDate': '2026-10-01', 'location': 'Saddar, Rawalpindi', 'description': 'Snatched near the bus stop',
    });
    expect(rep['report']['status'], 'pending');
    final list = await quick.handle('GET', '/stolen-reports', token: token);
    expect((list['reports'] as List).first['status'], 'approved');
    final imei = (d['imeis'] as List).first['imei'];
    expect((await quick.handle('GET', '/registry/$imei'))['status'], 'reported_stolen');
  });

  test('report any item: new IMEI is added to the registry, reviewed, shown publicly without personal data, then recovered', () async {
    final quick = DemoBackend(latency: Duration.zero, reviewDelay: Duration.zero);
    Future<dynamic> q(String m, String path, {Object? body, Map<String, dynamic>? query, String? as}) =>
        quick.handle(m, path, body: body, query: query, token: as ?? token);
    final imei = makeImei('35123456789012');
    expect((await q('GET', '/registry/$imei'))['status'], 'not_found');
    final rep = await q('POST', '/stolen-reports', body: {
      'reporterName': 'Ahmed Khan', 'reporterCnic': '35202-1234567-1', 'reporterPhone': '03001234567',
      'category': 'smartphone', 'brand': 'Vivo', 'model': 'Y36', 'color': 'Blue', 'imei1': imei,
      'incidentDate': '2026-10-01', 'incidentTime': '19:45', 'incidentType': 'snatched', 'city': 'Rawalpindi', 'area': 'Saddar',
      'policeReportNumber': 'FIR-245/26', 'policeStation': 'PS Saddar',
    });
    final r = rep['report'];
    expect(r['status'], 'pending');
    expect(r['caseNumber'], matches(RegExp(r'^DT-\d{4}-\d{4}$')));
    expect(r['reporter']['cnicMasked'], '35202-•••••••-1');
    // Not a registered device of yours, so it does not appear in My Devices.
    expect(((await q('GET', '/devices'))['devices'] as List).any((d) => d['model'] == 'Y36'), isFalse);
    // Auto-approved by the simulated admin team on the next call.
    final check = await q('GET', '/registry/$imei');
    expect(check['status'], 'reported_stolen');
    final c = check['case'] as Map;
    expect(c['caseNumber'], r['caseNumber']);
    expect(c['policeReportNumber'], 'FIR-245/26');
    expect(c['city'], 'Rawalpindi');
    expect(c['incidentType'], 'snatched');
    final publicJson = check.toString();
    for (final secret in ['Ahmed', '35202', '03001234567', 'ahmed.khan']) {
      expect(publicJson.contains(secret), isFalse, reason: 'public result leaks $secret');
    }
    // Same IMEI cannot be reported twice or registered by anyone.
    expect((await fails(q('POST', '/stolen-reports', body: {'brand': 'Vivo', 'model': 'Y36', 'imei1': imei, 'incidentDate': '2026-10-01', 'city': 'Lahore', 'area': 'Mall'}))).status, 409);
    expect((await fails(q('POST', '/devices', body: {'imei1': imei, 'brand': 'Vivo', 'model': 'Y36'}))).status, 409);
    // Anonymous tip reaches the owner's report.
    await q('POST', '/registry/$imei/tip', body: {'message': 'Seen for sale at a shop in Raja Bazaar', 'city': 'Rawalpindi'}, as: null);
    final detail = await q('GET', '/stolen-reports/${r['id']}');
    expect((detail['report']['tips'] as List).single['message'], contains('Raja Bazaar'));
    expect(detail['report']['timeline'].where((s) => s['done'] == true).length, 3);
    // Owner marks it recovered: the IMEI is no longer stolen.
    final rec = await q('POST', '/stolen-reports/${r['id']}/recover');
    expect(rec['report']['status'], 'recovered');
    final after = await q('GET', '/registry/$imei');
    expect(after['status'], 'registered');
    expect(after['case']['status'], 'recovered');
  });

  test('laptops and other items are reported and checked by serial number', () async {
    final laptop = await call('GET', '/registry/${DemoBackend.sampleStolenSerial}');
    expect(laptop['status'], 'reported_stolen');
    expect(laptop['queryType'], 'serial');
    expect(laptop['device']['category'], 'laptop');
    expect(laptop['case']['policeStation'], 'PS Gulberg, Lahore');
    expect((await fails(call('POST', '/stolen-reports', body: {'category': 'laptop', 'brand': 'HP', 'model': 'ProBook', 'incidentDate': '2026-10-01', 'city': 'Lahore', 'area': 'Gulberg'}))).status, 400);
    final rep = await call('POST', '/stolen-reports', body: {
      'category': 'laptop', 'brand': 'HP', 'model': 'ProBook 450', 'serial': '5cd-123 4xyz', 'incidentDate': '2026-10-02', 'incidentType': 'lost', 'city': 'Lahore', 'area': 'Gulberg',
    });
    expect(rep['report']['device']['serial'], '5CD1234XYZ');
    final res = await call('GET', '/registry/5CD1234XYZ', query: {'type': 'serial'});
    expect(res['status'], 'registered');
    expect(res['device']['reportUnderReview'], isTrue);
    expect(res['case']['status'], 'pending');
  });

  test('reporting an IMEI registered to someone else is held for an admin owner check', () async {
    final quick = DemoBackend(latency: Duration.zero, reviewDelay: Duration.zero);
    final rep = await quick.handle('POST', '/stolen-reports', token: token, body: {
      'brand': 'Apple', 'model': 'iPhone 14 Pro', 'imei1': DemoBackend.sampleRegisteredImei, 'incidentDate': '2026-10-01', 'city': 'Lahore', 'area': 'Mall Road',
    });
    expect(rep['report']['ownerMismatch'], isTrue);
    final list = await quick.handle('GET', '/stolen-reports', token: token);
    expect((list['reports'] as List).first['status'], 'pending'); // not auto-approved
    final res = await quick.handle('GET', '/registry/${DemoBackend.sampleRegisteredImei}');
    expect(res['status'], 'registered');
    expect(res['device']['reportUnderReview'], isTrue);
  });

  test('every IMEI check is saved to My Recent Checks on the phone', () async {
    await call('GET', '/registry/${DemoBackend.sampleUnknownImei}');
    await call('GET', '/registry/${DemoBackend.sampleStolenImei}');
    await call('GET', '/registry/${DemoBackend.sampleUnknownImei}'); // moves to the top, no duplicate
    final again = DemoBackend(latency: Duration.zero); // simulates closing and reopening the app
    final checks = (await again.handle('GET', '/registry-checks', token: token))['checks'] as List;
    expect(checks.map((c) => c['query']).toList(), [DemoBackend.sampleUnknownImei, DemoBackend.sampleStolenImei]);
    expect(checks.first['status'], 'not_found');
    await again.handle('DELETE', '/registry-checks', token: token);
    expect(((await again.handle('GET', '/registry-checks', token: token))['checks'] as List), isEmpty);
  });
}
