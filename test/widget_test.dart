import 'dart:ui' show Size;

import 'package:archer_fm/hero/hero_assets.dart';
import 'package:archer_fm/hero/hero_stage.dart';
import 'package:archer_fm/hero/hero_catalog.dart';
import 'package:archer_fm/hero/hero_manifest.dart';
import 'package:archer_fm/hero/hero_viewer_screen.dart';
import 'package:archer_fm/main.dart';
import 'package:flutter/widgets.dart' show CustomPaint;
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _fakeManifest(String heroId) {
  final animations = <String, dynamic>{};
  for (final state in heroStates) {
    for (final direction in heroDirections) {
      final name = '${state}_$direction';
      animations[name] = {
        'loop': state == 'idle' || state == 'walk' || state == 'run',
        'frame_duration_ms': 100,
        'frames': ['$name#0', '$name#1'],
        'events': <Map<String, dynamic>>[],
      };
    }
  }
  return {
    'hero_id': heroId,
    'frame_size': {'width': 192, 'height': 192},
    'pivot': {'x': 0.5, 'y': 0.86},
    'source': {'fps': 12},
    'atlases': [
      {
        'animation': 'idle_s',
        'image': 'atlases/idle_s.png',
        'meta': 'atlases/idle_s.json',
      },
    ],
    'animations': animations,
  };
}

class _PreloadedRangerLoader extends HeroAssetLoader {
  _PreloadedRangerLoader(this.manifest, this.sheet);

  final HeroManifest manifest;
  final AtlasSheet sheet;

  @override
  String get heroId => 'ranger';

  @override
  Future<HeroManifest> loadManifest() async => manifest;

  @override
  Future<AtlasSheet> loadSheet(
    HeroManifest manifest,
    String animation,
  ) async {
    if (animation != 'idle_s') {
      throw UnsupportedError('This production asset test loads idle_s only');
    }
    return sheet;
  }
}

class _FakeLoader extends HeroAssetLoader {
  _FakeLoader(this.hero);

  final HeroDefinition hero;

  @override
  String get heroId => hero.id;

  @override
  Future<HeroManifest> loadManifest() async =>
      HeroManifest.fromJson(_fakeManifest(hero.id));

  @override
  Future<AtlasSheet> loadSheet(HeroManifest manifest, String animation) async {
    throw UnsupportedError('no bitmap in widget test');
  }
}

Future<void> _pumpLoaded(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1200, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(ArcherFmApp(loaderFactory: _FakeLoader.new));
  await tester.tap(find.text('الأبطال'));
  await tester.pump();
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

void main() {
  testWidgets('app starts on the Ranger idle animation with all controls', (
    tester,
  ) async {
    await _pumpLoaded(tester);
    expect(find.text('قاعة الأبطال · الرامي المتوازن'), findsOneWidget);
    expect(find.text('64 حركة'), findsOneWidget);
    for (final label in ['وقوف', 'هجوم', 'مهارة', 'تفادي', 'موت']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.textContaining('idle_s'), findsOneWidget);
    expect(find.text('الرامي المتوازن'), findsWidgets);
  });

  testWidgets('switching state and direction swaps the active clip', (
    tester,
  ) async {
    await _pumpLoaded(tester);
    await tester.ensureVisible(find.text('هجوم'));
    await tester.pump();
    await tester.tap(find.text('هجوم'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.textContaining('attack_s'), findsOneWidget);

    await tester.ensureVisible(find.byTooltip('شرق'));
    await tester.pump();
    await tester.tap(find.byTooltip('شرق'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.textContaining('attack_e'), findsOneWidget);
  });

  testWidgets('the hero picker switches to another hero and reloads it', (
    tester,
  ) async {
    await _pumpLoaded(tester);
    expect(find.text('قاعة الأبطال · الرامي المتوازن'), findsOneWidget);

    await tester.ensureVisible(find.text('Flame'));
    await tester.pump();
    await tester.tap(find.text('Flame'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }

    expect(find.text('قاعة الأبطال · فارس اللهب'), findsOneWidget);
    expect(find.textContaining('idle_s'), findsOneWidget);
    expect(find.text('فارس اللهب · قريب المدى · إلحاق ضرر'), findsOneWidget);
  });
  testWidgets('the production Ranger atlas is loaded and painted', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // Decode the actual bundled manifest, atlas metadata and PNG outside the
    // widget test's fake-async clock, then inject that real decoded sheet into
    // the production screen so its painter is tested deterministically.
    final bundleLoader = BundleHeroAssetLoader(heroCatalog.first);
    late HeroManifest manifest;
    late AtlasSheet sheet;
    await tester.runAsync(() async {
      manifest = await bundleLoader.loadManifest();
      sheet = await bundleLoader.loadSheet(manifest, 'idle_s');
    });
    addTearDown(bundleLoader.dispose);

    await tester.pumpWidget(
      ArcherFmApp(
        loaderFactory: (_) => _PreloadedRangerLoader(manifest, sheet),
      ),
    );
    await tester.tap(find.text('الأبطال'));
    await tester.pump();
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 25));
    }

    expect(find.text('قاعة الأبطال · الرامي المتوازن'), findsOneWidget);
    expect(find.text('64 حركة'), findsOneWidget);
    final stagePaint = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .firstWhere((widget) => widget.painter is HeroStagePainter);
    final painter = stagePaint.painter! as HeroStagePainter;
    expect(painter.sheet, same(sheet));
    expect(painter.frameId, startsWith('ranger_idle_s_'));
    expect(painter.sheet!.rectFor(painter.frameId!), isNotNull);
    expect(painter.sheet!.width, greaterThan(0));
    expect(painter.sheet!.height, greaterThan(0));
  });

}
