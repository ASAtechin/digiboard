// Golden images of each kind of screen at 1920x1080 and 1366x768, in English
// and Hindi, with the bundled fonts (SC-A). They also check that no text on a
// 1920 px screen is drawn smaller than the minimum (28 px) once every scale
// on the way has been applied. Update with:
//   flutter test --update-goldens test/goldens_test.dart
import 'dart:convert';
import 'package:digiboard_app/platform/display_controller.dart';
import 'package:digiboard_app/platform/display_gate.dart';
import 'package:digiboard_app/platform/display_store.dart';
import 'package:digiboard_app/platform/platform_client.dart';
import 'package:digiboard_app/platform/platform_display.dart';
import 'package:digiboard_app/platform/screen_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'platform/fake_platform.dart';

final _png = base64.decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==');

Future<void> _loadFonts() async {
  const families = {
    'Noto Serif': ['NotoSerif-Regular.ttf', 'NotoSerif-Bold.ttf'],
    'Noto Serif Display': ['NotoSerifDisplay-Regular.ttf'],
    'Noto Sans': ['NotoSans-Regular.ttf', 'NotoSans-Bold.ttf'],
    'Noto Serif Devanagari': ['NotoSerifDevanagari-Regular.ttf', 'NotoSerifDevanagari-Bold.ttf'],
    'Noto Sans Devanagari': ['NotoSansDevanagari-Regular.ttf', 'NotoSansDevanagari-Bold.ttf'],
    'Noto Sans Math': ['NotoSansMath-Regular.ttf'],
  };
  for (final entry in families.entries) {
    final loader = FontLoader(entry.key);
    for (final file in entry.value) {
      loader.addFont(rootBundle.load('assets/fonts/$file'));
    }
    await loader.load();
  }
}

/// The smallest text drawn on screen, in physical pixels, with what it says.
({double size, String text}) _smallestText(WidgetTester tester) {
  var smallest = (size: double.infinity, text: '');
  void visit(RenderObject o) {
    if (o is RenderParagraph && o.attached && o.size.width > 0) {
      final scale = o.getTransformTo(null).getMaxScaleOnAxis();
      void span(InlineSpan s, double? inherited) {
        if (s is TextSpan) {
          final size = (s.style?.fontSize ?? inherited ?? 14) * o.textScaler.scale(1) * scale;
          if ((s.text ?? '').trim().isNotEmpty && size < smallest.size) smallest = (size: size, text: s.text!);
          for (final c in s.children ?? const <InlineSpan>[]) {
            span(c, s.style?.fontSize ?? inherited);
          }
        }
      }

      span(o.text, null);
    }
    o.visitChildren(visit);
  }

  visit(tester.binding.renderViews.first);
  return smallest;
}

void main() {
  setUpAll(_loadFonts);

  Future<DisplayController> screenFor(WidgetTester tester, FakePlatform server) async {
    final c = DisplayController(
      client: PlatformClient('https://platform.test/v1', client: server.client),
      store: MemoryDisplayStore(),
      now: () => DateTime(2026, 11, 2, 9, 0),
    );
    await tester.runAsync(() async {
      await c.start();
      server.claimed = true;
      await c.pollPairing();
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    PlatformDisplay.controller = c;
    addTearDown(() {
      PlatformDisplay.controller = null;
      c.dispose();
    });
    return c;
  }

  FakePlatform lobby({String language = 'en'}) => FakePlatform()
    ..mode = 'lobby'
    ..language = language
    ..branding = {'shortName': null, 'tagline': 'Learning together since 1998', 'primaryColor': '#1D4ED8', 'accentColor': null, 'logoVersion': null}
    ..cards = [
      FakePlatform.eventCard('Annual sports day'),
      {
        'id': 'transport.bus_delay:r12',
        'type': 'transport.bus_delay',
        'heading': 'Bus delays',
        'expiresAt': '2026-11-02T04:30:00Z',
        'values': {'route': '12', 'delay': 15, 'status': 'late'},
        'lines': [
          {'key': 'route', 'label': 'Route', 'text': '12'},
          {'key': 'delay', 'label': 'Late by', 'text': '15 min'},
          {'key': 'status', 'label': 'Status', 'text': 'Running late'},
        ],
      },
    ]
    ..notices = [
      {'id': 'n1', 'title': 'Inspection', 'body': 'Inspectors visit on Thursday.', 'startsAt': '2026-11-02T02:00:00Z', 'endsAt': '2026-11-02T12:00:00Z', 'expiresAt': '2026-11-02T04:00:00Z'},
    ]
    ..tickers = [
      {'id': 't1', 'text': 'Winter uniform from Monday, 9 November', 'expiresAt': '2026-11-02T04:00:00Z'},
    ]
    ..posters = [FakePlatform.poster('p1', 'Annual day, 20 November')]
    ..posterBytes['p1'] = _png;

  final cases = <String, FakePlatform Function()>{
    'classroom': () => FakePlatform()..cards = [FakePlatform.eventCard('Annual sports day')],
    'lobby': lobby,
    'lobby-hi': () => lobby(language: 'both'),
    'staff-room': () => FakePlatform()
      ..mode = 'staff_room'
      ..cards = [FakePlatform.substitutionCard('Arjun Joshi', 'Divya Verma'), FakePlatform.eventCard('Staff meeting')]
      ..tickers = [
        {'id': 't1', 'text': 'Report cards due on Friday', 'expiresAt': '2026-11-02T04:00:00Z'},
      ],
  };

  for (final size in const [Size(1920, 1080), Size(1366, 768)]) {
    for (final entry in cases.entries) {
      testWidgets('${entry.key} at ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
        await tester.binding.setSurfaceSize(size);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(() {
          tester.binding.setSurfaceSize(null);
          tester.view.reset();
        });
        final c = await screenFor(tester, entry.value());
        await tester.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, home: DisplayGate(controller: c)));
        await tester.pump(const Duration(seconds: 1));
        await expectLater(find.byType(DisplayGate), matchesGoldenFile('goldens/${entry.key}-${size.width.toInt()}.png'));
        if (size.width == 1920) {
          final smallest = _smallestText(tester);
          expect(smallest.size, greaterThanOrEqualTo(minScreenText - 0.5), reason: '"${smallest.text}" is drawn at ${smallest.size.toStringAsFixed(1)} px');
        }
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
}
