import 'dart:ui' as ui;

import 'package:archer_fm/hero/hero3d.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Hero3D loads all four hero bins and exposes ready state', () async {
    for (final id in const ['ranger', 'flame', 'storm', 'shadow']) {
      final hero = Hero3D(id, height: 90);
      expect(hero.isReady, isFalse);
      await hero.load();
      expect(hero.isReady, isTrue, reason: '$id should load');
      expect(hero.anim, 'idle');
      expect(hero.hp, 100);
      hero.dispose();
    }
  });

  test('Hero3D chains five distinct combo steps with a forgiving tap window', () async {
    final hero = Hero3D('ranger', height: 90);
    await hero.load();
    final strikes = <int>[];
    hero.onStrike = strikes.add;

    const hitDurations = [.20, .20, .24, .30, .55];
    for (var step = 0; step < 5; step++) {
      hero.attack();
      expect(hero.anim, 'attack${step + 1}');
      expect(hero.comboCount, step + 1);
      expect(hero.attackSerial, step + 1);
      hero.update(const [.12, .12, .14, .17, .32][step]);
      expect(strikes, contains(step));
      hero.update(hitDurations[step]);
    }

    expect(strikes, [0, 1, 2, 3, 4]);
    expect(hero.comboCount, 0, reason: 'the fifth hit closes the combo');
    hero.dispose();
  });

  test('every hero combo step emits a visible strike effect, with a fifth-hit finisher', () async {
    const heroes = ['ranger', 'flame', 'shadow', 'storm'];
    const delays = [.10, .10, .12, .15, .30];
    const clipDurations = [.20, .20, .24, .30, .55];

    for (final id in heroes) {
      final hero = Hero3D(id, height: 90);
      await hero.load();

      for (var step = 0; step < 5; step++) {
        hero.attack();
        // Advance to the scheduled strike; newly spawned effects retain the
        // portion of the frame after the strike, even on a long frame.
        hero.update(delays[step]);
        // Ranged hit callbacks are staggered after the projectile launches.
        hero.update(.01);

        final effects = hero.activeEffectTypes;
        expect(
          effects,
          contains((id == 'ranger' || id == 'storm') ? 'shot' : 'arc'),
          reason: '$id combo hit ${step + 1} must render its strike effect',
        );
        expect(
          effects,
          contains('impact'),
          reason: '$id combo hit ${step + 1} must render an impact burst',
        );
        final recorder = ui.PictureRecorder();
        hero.paintCombatEffects(ui.Canvas(recorder));
        recorder.endRecording().dispose();

        if (step == 4 && id != 'ranger' && id != 'storm') {
          expect(effects, contains('ring'),
              reason: '$id fifth melee hit must render its finisher ring');
          expect(effects, contains('spark'),
              reason: '$id fifth melee hit must render impact sparks');
        }

        hero.update(clipDurations[step]);
      }

      hero.dispose();
    }
  });

  test('Hero3D resets the combo after its link window expires', () async {
    final hero = Hero3D('shadow', height: 90);
    await hero.load();
    hero.attack();
    hero.update(.31);
    expect(hero.comboCount, 1);
    hero.update(.73);
    expect(hero.comboCount, 0);
    hero.attack();
    expect(hero.anim, 'attack1');
    hero.dispose();
  });

  test('Hero3D supports core movement commands', () async {
    final hero = Hero3D('flame', height: 90);
    await hero.load();

    hero.attack();
    expect(hero.anim, startsWith('attack'));
    hero.update(0.5, Offset.zero);
    hero.dash();
    // dash may or may not trigger depending on state; just ensure no crash
    hero.update(0.3, Offset.zero);

    hero.revive(100);
    expect(hero.isDead, isFalse);
    hero.hurt(20);
    expect(hero.hp, 80);
    hero.hurt(200);
    expect(hero.isDead, isTrue);

    hero.revive(100);
    expect(hero.hp, 100);
    expect(hero.isDead, isFalse);

    for (var n = 1; n <= 4; n++) {
      hero.revive(100);
      final ok = hero.ultimate(n);
      expect(ok, isTrue, reason: 'ult$n should trigger from idle');
    }
    hero.dispose();
  });

  test('all 16 hero ultimates emit their own signature visual effect', () async {
    const signatures = {
      'ranger': ['starArrow', 'piercingArrow', 'leaf', 'snipeMark'],
      'flame': ['burnRune', 'fireMeteor', 'brandMark', 'phoenixWing'],
      'shadow': ['shadowAfterimage', 'shadowCross', 'poisonCloud', 'darkVortex'],
      'storm': ['lightningBolt', 'chainArc', 'stormField', 'thunderPillar'],
    };

    for (final entry in signatures.entries) {
      for (var slot = 1; slot <= 4; slot++) {
        final hero = Hero3D(entry.key, height: 90);
        await hero.load();
        expect(hero.ultimate(slot), isTrue,
            reason: '${entry.key} ultimate $slot should activate');
        hero.update(.08);
        expect(
          hero.activeEffectTypes,
          contains(entry.value[slot - 1]),
          reason: '${entry.key} ultimate $slot needs its signature effect',
        );

        // Exercise the real Canvas painter, not only the effect queue.
        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder);
        hero.paintCombatEffects(canvas);
        recorder.endRecording().dispose();
        hero.dispose();
      }
    }
  });
}
