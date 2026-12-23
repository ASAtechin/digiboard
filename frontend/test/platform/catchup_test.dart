// SC (docs/features/screens/plan.md): the screen takes its colours from the
// shared tokens; cards rotate in pages; the screen's own words follow the
// language the school chose, and large text scales everything; Refresh now
// draws the screen again and reports it; posters and the running line show on
// lobby screens only, and a poster needs its picture.
import 'dart:convert';
import 'package:digiboard_app/platform/display_controller.dart';
import 'package:digiboard_app/platform/display_gate.dart';
import 'package:digiboard_app/platform/display_models.dart';
import 'package:digiboard_app/platform/display_store.dart';
import 'package:digiboard_app/platform/platform_client.dart';
import 'package:digiboard_app/platform/screen_widgets.dart';
import 'package:digiboard_app/platform/screen_words.dart';
import 'package:digiboard_app/themes/design_system.dart';
import 'package:digiboard_app/themes/tokens.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'fake_platform.dart';

final _png = base64.decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==');

ScreenCard _card(int i) => ScreenCard.fromJson({
  'id': 'transport.bus_delay:r$i',
  'type': 'transport.bus_delay',
  'heading': 'Bus delays',
  'expiresAt': '2026-11-02T04:30:00Z',
  'values': {'route': '$i', 'delay': 10 + i, 'status': 'late'},
  'lines': [
    {'key': 'route', 'label': 'Route', 'text': '$i'},
    {'key': 'status', 'label': 'Status', 'text': 'Running late'},
  ],
});

void main() {
  late FakePlatform server;
  var clock = DateTime(2026, 11, 2, 9, 0);
  final reloads = <int>[];

  Future<DisplayController> paired() async {
    final c = DisplayController(
      client: PlatformClient('https://platform.test/v1', client: server.client),
      store: MemoryDisplayStore(),
      now: () => clock,
      reloadView: (c) => reloads.add(c.viewGeneration),
    );
    addTearDown(c.dispose);
    await c.start();
    server.claimed = true;
    await c.pollPairing();
    await Future<void>.delayed(Duration.zero);
    return c;
  }

  DisplayController liveWith(FakePlatform server) {
    final c = DisplayController(
      client: PlatformClient('https://platform.test/v1', client: server.client),
      store: MemoryDisplayStore(),
      now: () => DateTime(2026, 11, 2, 9, 0),
    );
    c.feed = DisplayFeed.fromJson(server.feed());
    c.status = DisplayStatus.live;
    c.savedAt = DateTime(2026, 11, 2, 9, 0);
    return c;
  }

  setUp(() {
    server = FakePlatform();
    clock = DateTime(2026, 11, 2, 9, 0);
    reloads.clear();
  });

  test('colours come from the shared tokens (dark column); the emergency colours stay', () {
    expect(StTokens.hash, matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(DesignSystem.background, StTokens.darkBackground);
    expect(DesignSystem.primary, StTokens.darkPrimary);
    expect(DesignSystem.ink, StTokens.darkForeground);
    expect(DesignSystem.emergency, const Color(0xFFB71C1C));
  });

  testWidgets('cards come three to a page, then the next page; dots show which page', (tester) async {
    final cards = [for (var i = 1; i <= 5; i++) _card(i)];
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(scrollDirection: Axis.horizontal, child: SizedBox(width: 1920, child: CardsStrip(cards: cards))))));
    expect(find.text('Route: 1'), findsOneWidget);
    expect(find.text('Route: 4'), findsNothing);
    expect(find.byKey(const ValueKey('card-pages')), findsOneWidget);
    await tester.pump(const Duration(seconds: 12));
    expect(find.text('Route: 1'), findsNothing);
    expect(find.text('Route: 4'), findsOneWidget);
    expect(find.text('Route: 5'), findsOneWidget);
    await tester.pump(const Duration(seconds: 12));
    expect(find.text('Route: 1'), findsOneWidget);
  });

  test('the screen\'s words: English, Hindi, or both; a card\'s heading, labels and fixed words too', () {
    const en = ScreenWords('en'), hi = ScreenWords('hi'), both = ScreenWords('both');
    expect(en.t('Whole school'), 'Whole school');
    expect(hi.t('Whole school'), 'पूरा विद्यालय');
    expect(both.t('Whole school'), 'Whole school · पूरा विद्यालय');
    expect(both.stacked('Staff room'), 'Staff room\nस्टाफ़ रूम');
    expect(hi.cardHeading('transport.bus_delay', 'Bus delays'), 'बस में देरी');
    expect(hi.cardLabel('route', 'Route'), 'रूट');
    expect(hi.cardText('Running late'), 'देर से चल रही है');
    // A word with no Hindi stays English; so do names and numbers.
    expect(hi.t('Something new'), 'Something new');
    expect(hi.cardText('Class 6'), 'Class 6');
  });

  testWidgets('a lobby screen set to Hindi says so in Hindi; large text scales everything by 1.25', (tester) async {
    final s = FakePlatform()
      ..mode = 'lobby'
      ..language = 'hi'
      ..textSize = 'large';
    final c = liveWith(s);
    await tester.binding.setSurfaceSize(const Size(1920, 1080));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: DisplayGate(controller: c)));
    expect(find.text('अपडेट 09:00'), findsOneWidget);
    final scaler = MediaQuery.of(tester.element(find.byKey(const ValueKey('view-0')))).textScaler;
    expect(scaler.scale(10), 12.5);
    await tester.pumpWidget(const SizedBox());
  });

  test('Refresh now: a newer reload version draws the screen again once, and the heartbeat reports it', () async {
    final c = await paired();
    expect(c.runningReload, 0);
    expect(reloads, isEmpty);
    expect(jsonDecode(server.heartbeats.last)['reloadVersion'], 0);
    server.reloadVersion = 1;
    await c.refresh();
    expect(reloads, [1]);
    expect(c.viewGeneration, 1);
    await Future<void>.delayed(Duration.zero);
    expect(jsonDecode(server.heartbeats.last)['reloadVersion'], 1);
    await c.refresh();
    expect(reloads, [1], reason: 'the same version again is not a new Refresh now');
  });

  test('a poster shows only once its picture arrived; withdrawn, it goes with its picture', () async {
    server
      ..mode = 'lobby'
      ..posters = [FakePlatform.poster('p1', 'Annual day')]
      ..posterBytes['p1'] = _png;
    final c = await paired();
    await Future<void>.delayed(Duration.zero);
    expect(c.posters.map((p) => p.title), ['Annual day']);
    expect(c.posterImage(c.posters.single), isNotNull);
    expect(server.posterRequests, 1);

    await c.refresh();
    await Future<void>.delayed(Duration.zero);
    expect(server.posterRequests, 1, reason: 'the same version is not fetched again');

    server.posters = [];
    await c.refresh();
    await Future<void>.delayed(Duration.zero);
    expect(c.posters, isEmpty);
    expect(c.posterImages, isEmpty);
  });

  test('a poster whose picture is not there (404) stays off the screen', () async {
    server
      ..mode = 'lobby'
      ..posters = [FakePlatform.poster('p2', 'No picture yet')];
    final c = await paired();
    await Future<void>.delayed(Duration.zero);
    expect(c.feed!.posters, hasLength(1));
    expect(c.posters, isEmpty);
  });

  testWidgets('a lobby screen shows the poster with its end date, and the running line; a drill takes both away', (tester) async {
    final s = FakePlatform()
      ..mode = 'lobby'
      ..posters = [FakePlatform.poster('p1', 'Annual day')]
      ..tickers = [
        {'id': 't1', 'text': 'Winter uniform from Monday', 'expiresAt': '2026-11-02T04:00:00Z'},
      ];
    final c = liveWith(s);
    c.posterImages['p1:v1'] = _png;
    final semantics = tester.ensureSemantics();
    await tester.binding.setSurfaceSize(const Size(1920, 1080));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: DisplayGate(controller: c)));
    expect(find.byKey(const ValueKey('poster-p1')), findsOneWidget);
    expect(find.text('Until 20 Nov'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Annual day')), findsOneWidget);
    expect(find.text('Winter uniform from Monday'), findsOneWidget);

    c.alerts = [ScreenAlert(id: 'a1', kind: 'drill', severity: 'emergency', message: 'Fire drill', version: 1)];
    c.notifyListeners();
    await tester.pump();
    expect(find.byKey(const ValueKey('poster-p1')), findsNothing);
    expect(find.text('Winter uniform from Monday'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    semantics.dispose();
  });

  testWidgets('a classroom screen never shows posters or the running line', (tester) async {
    final s = FakePlatform()
      ..mode = 'classroom'
      ..posters = [FakePlatform.poster('p1', 'Annual day')]
      ..tickers = [
        {'id': 't1', 'text': 'Winter uniform from Monday', 'expiresAt': '2026-11-02T04:00:00Z'},
      ];
    final c = liveWith(s);
    c.posterImages['p1:v1'] = _png;
    await tester.binding.setSurfaceSize(const Size(1920, 1080));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: DisplayGate(controller: c)));
    expect(find.byKey(const ValueKey('poster-p1')), findsNothing);
    expect(find.text('Winter uniform from Monday'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
