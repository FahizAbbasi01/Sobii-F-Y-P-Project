// End-to-end UI tests: run the real app (router, screens, widgets) against the
// in-app demo backend on a phone-sized screen and tap through the main flows.
import 'package:devicetrust/core/imei.dart';
import 'package:devicetrust/demo/catalog.dart';
import 'package:devicetrust/demo/demo_backend.dart';
import 'package:devicetrust/main.dart';
import 'package:devicetrust/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> pumpUntil(WidgetTester t, Finder f, {int tries = 150}) async {
  for (var i = 0; i < tries; i++) {
    await t.pump(const Duration(milliseconds: 100));
    if (f.evaluate().isNotEmpty) return;
  }
  final visible = find.byType(Text).evaluate().map((e) => (e.widget as Text).data ?? '').where((s) => s.trim().isNotEmpty).take(60).join(' | ');
  throw TestFailure('Timed out waiting for: $f\nVisible text: $visible');
}

/// Floating snackbars sit over the bottom of the screen for a few seconds; wait for them
/// to go away so taps land on the buttons underneath (as a real user would).
Future<void> waitForSnackbars(WidgetTester t) async {
  for (var i = 0; i < 60 && find.byType(SnackBar).evaluate().isNotEmpty; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> tapOn(WidgetTester t, Finder f) async {
  await pumpUntil(t, f);
  await waitForSnackbars(t);
  await t.ensureVisible(f.first);
  await t.pump(const Duration(milliseconds: 300));
  await t.tap(f.first, warnIfMissed: false);
  await t.pump(const Duration(milliseconds: 300));
}

Finder field(String label) =>
    find.descendant(of: find.widgetWithText(AppField, label), matching: find.byType(TextFormField));

Future<void> typeInto(WidgetTester t, String label, String text) async {
  final f = field(label);
  await pumpUntil(t, f);
  await t.ensureVisible(f.first);
  await t.enterText(f.first, text);
  await t.pump(const Duration(milliseconds: 100));
}

Future<void> pickFromDropdown(WidgetTester t, String label, String item) async {
  final dd = find.descendant(of: find.widgetWithText(AppDropdown<String>, label), matching: find.byType(DropdownButtonFormField<String>));
  await tapOn(t, dd);
  await t.pump(const Duration(milliseconds: 500));
  await t.tap(find.text(item).last);
  await t.pump(const Duration(milliseconds: 500));
}

/// Launch the app, skip onboarding and sign in with the demo account.
Future<void> startSignedIn(WidgetTester t, {Duration reviewDelay = const Duration(seconds: 20)}) async {
  t.view.physicalSize = const Size(1080, 2400); // ~393 x 873 dp, a typical Android phone
  t.view.devicePixelRatio = 2.75;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({});
  await t.pumpWidget(buildApp(demo: DemoBackend(latency: const Duration(milliseconds: 20), reviewDelay: reviewDelay)));
  await pumpUntil(t, find.text('Discover Trusted Phones'));
  await tapOn(t, find.text('Skip'));
  await pumpUntil(t, find.text('Welcome Back'));
  expect(find.textContaining('Demo'), findsNothing);
  await typeInto(t, 'Email', DemoBackend.demoEmail);
  await typeInto(t, 'Password', DemoBackend.demoPassword);
  await tapOn(t, find.widgetWithText(AppButton, 'Log In'));
  await pumpUntil(t, find.text('Find Your Next Phone'));
}

void main() {
  testWidgets('splash, onboarding, demo login and home dashboard', (t) async {
    await startSignedIn(t);
    await pumpUntil(t, find.text('Shop by Category'));
    await pumpUntil(t, find.text('Latest Listings'));
    await pumpUntil(t, find.text('Top Brands'));
    expect(find.textContaining('Demo'), findsNothing);
    expect(find.textContaining('DEMO'), findsNothing);
    // Notifications screen
    await tapOn(t, find.byTooltip('Notifications'));
    await pumpUntil(t, find.text('Welcome to DeviceTrust'));
  });

  testWidgets('browse + search, request to buy, confirm transfer, become owner', (t) async {
    await startSignedIn(t);
    // A Home category tile opens Explore filtered to that category.
    await tapOn(t, find.byKey(const Key('home-cat-tablet')));
    await pumpUntil(t, find.text('${catalog.where((c) => c.category == 'tablet').length} tablets found'));
    await tapOn(t, find.byKey(const Key('cat-all')));
    await pumpUntil(t, find.text('${catalog.length} items found'));
    await tapOn(t, find.byKey(const Key('cat-keypad')));
    await pumpUntil(t, find.text('${catalog.where((c) => c.category == 'keypad').length} phones found'));
    await tapOn(t, find.byKey(const Key('cat-all')));
    await pumpUntil(t, find.text('${catalog.length} items found'));
    final search = find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == 'Search brand, model…');
    await t.enterText(search, 'iphone 14');
    await t.pump(const Duration(milliseconds: 600));
    await pumpUntil(t, find.text('1 item found'));
    await tapOn(t, find.text('Apple iPhone 14 Pro'));
    await tapOn(t, find.text('Request to Buy'));
    await tapOn(t, find.text('Send request'));
    await tapOn(t, find.text('Open transfer'));
    await tapOn(t, find.text('Your confirmation needed'));
    await tapOn(t, find.text('Confirm transfer'));
    await tapOn(t, find.text('I confirm'));
    await pumpUntil(t, find.text('View my device'));
    expect(find.text('Completed'), findsWidgets);
    await tapOn(t, find.text('View my device'));
    await pumpUntil(t, find.text('Ownership history'));
    expect(find.textContaining('(current owner)'), findsOneWidget);
  });

  testWidgets('IMEI verification with the sample registry', (t) async {
    await startSignedIn(t);
    await tapOn(t, find.text('Check IMEI'));
    // Invalid input is rejected on the phone before any lookup.
    await typeInto(t, '15-digit IMEI', '490154203237519');
    await tapOn(t, find.text('Verify IMEI'));
    await pumpUntil(t, find.textContaining('Check digit is wrong'));
    // Sample IMEIs from the demo registry.
    await tapOn(t, find.byKey(const Key('sample-Reported stolen')));
    await pumpUntil(t, find.text('Reported Stolen'));
    expect(find.textContaining('NOT an official PTA'), findsOneWidget);
    // Public case details, never the owner's personal data.
    await pumpUntil(t, find.text('FIR-118/26'));
    expect(find.text('Theft case'), findsOneWidget);
    expect(find.byKey(const Key('send-tip')), findsOneWidget);
    await tapOn(t, find.byKey(const Key('sample-Not found')));
    await pumpUntil(t, find.text('Not Found'));
    // A new IMEI: register it, report it, or check with PTA.
    await pumpUntil(t, find.text('It was stolen from me — report it'));
    expect(find.text('This is my phone — register it'), findsOneWidget);
    expect(find.text('Check with PTA (official)'), findsOneWidget);
    await pumpUntil(t, find.text('My Recent Checks'));
    await tapOn(t, find.byKey(const Key('sample-Registered')));
    await pumpUntil(t, find.textContaining('Apple iPhone 14 Pro'));
    // Laptops are checked by serial number.
    await tapOn(t, find.byKey(const Key('sample-Stolen laptop')));
    await pumpUntil(t, find.text('FIR-761/26'));
    expect(find.text('Reported Stolen'), findsOneWidget);
  });

  testWidgets('register a phone, list it, accept the simulated buyer and transfer it', (t) async {
    await startSignedIn(t);
    await tapOn(t, find.text('Sell'));
    await tapOn(t, find.text('Register a new phone & sell it'));
    final body = '35${DateTime.now().millisecondsSinceEpoch}'.substring(0, 14);
    await typeInto(t, 'IMEI 1', body + Imei.checkDigit(body).toString());
    await pickFromDropdown(t, 'Brand', 'Samsung');
    await typeInto(t, 'Model', 'Galaxy A35');
    await typeInto(t, 'Storage (GB)', '128');
    await tapOn(t, find.byType(CheckboxListTile));
    await tapOn(t, find.text('Register & continue to listing'));
    await pumpUntil(t, find.text('Create Listing'));
    await typeInto(t, 'Price (PKR)', '68000');
    await tapOn(t, find.widgetWithText(ChoiceChip, 'Good'));
    await pickFromDropdown(t, 'City', 'Rawalpindi');
    await tapOn(t, find.text('Publish listing'));
    await tapOn(t, find.text('View requests'));
    await pumpUntil(t, find.textContaining('Sara Malik'));
    await tapOn(t, find.widgetWithText(AppButton, 'Accept'));
    await tapOn(t, find.widgetWithText(TextButton, 'Accept'));
    await tapOn(t, find.text('Confirm transfer'));
    await tapOn(t, find.text('I confirm'));
    await pumpUntil(t, find.text('Completed'));
  });

  testWidgets('report a device stolen; admin review approves it', (t) async {
    await startSignedIn(t, reviewDelay: Duration.zero);
    await tapOn(t, find.text('Profile'));
    await tapOn(t, find.text('My devices'));
    await tapOn(t, find.text('Samsung Galaxy S22'));
    await tapOn(t, find.text('Report stolen'));
    // Step 1: your details (name, phone, email and city come from the profile).
    await pumpUntil(t, find.text('Your details'));
    await typeInto(t, 'CNIC number', '35202-1234567-1');
    await tapOn(t, find.widgetWithText(AppButton, 'Next'));
    // Step 2: the item is the registered device.
    await pumpUntil(t, find.text('Which item was stolen?'));
    await pumpUntil(t, find.text('Registered to you in DeviceTrust'));
    await tapOn(t, find.widgetWithText(AppButton, 'Next'));
    // Step 3: the incident (date defaults to today).
    await pumpUntil(t, find.text('What happened?'));
    await tapOn(t, find.byKey(const Key('inc-snatched')));
    await typeInto(t, 'Area / place', 'Saddar');
    await typeInto(t, 'FIR number (if filed)', 'FIR-245/26');
    await tapOn(t, find.widgetWithText(AppButton, 'Next'));
    // Step 4: review and submit.
    await pumpUntil(t, find.text('Check and submit'));
    await tapOn(t, find.widgetWithText(AppButton, 'Submit report'));
    await tapOn(t, find.widgetWithText(TextButton, 'Submit'));
    await pumpUntil(t, find.text('Report submitted'));
    expect(find.textContaining('DT-'), findsWidgets);
    await tapOn(t, find.widgetWithText(AppButton, 'Done'));
    // Review delay is zero in this test, so the admin approval lands straight away.
    await pumpUntil(t, find.text('This device is flagged stolen. It cannot be listed or transferred.'));
  });

  testWidgets('direct ownership transfer to a simulated user', (t) async {
    await startSignedIn(t);
    await tapOn(t, find.text('Profile'));
    await tapOn(t, find.text('My devices'));
    await tapOn(t, find.text('Infinix Note 30'));
    await tapOn(t, find.text('Transfer ownership directly'));
    await tapOn(t, find.text('ali.raza@devicetrust.pk'));
    await tapOn(t, find.text('Start transfer'));
    await tapOn(t, find.widgetWithText(TextButton, 'Start'));
    await tapOn(t, find.text('Confirm transfer'));
    await tapOn(t, find.text('I confirm'));
    await pumpUntil(t, find.text('Completed'));
  });
}
