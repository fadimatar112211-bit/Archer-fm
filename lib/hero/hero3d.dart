// أبطال 3D مباشر (CPU skinning + Canvas.drawVertices) بدون مكتبات للرسم.
// pubspec assets:  - assets/heroes3d/   و  - assets/audio/flame/
// final hero = Hero3D('ranger', height: 90); await hero.load();   // flame ranger shadow storm
// بكل إطار: hero.update(dt, joystick); hero.paint(canvas);
// attack() dash() ultimate(1..4) hurt(n) revive()  +  onHit, targets, onSound
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;

class _Clip {
  final int frames;
  final double secs;
  final bool loop;
  const _Clip(this.frames, this.secs, [this.loop = false]);
}

const Map<String, _Clip> _clips = {
  'idle': _Clip(6, 2.513, true),
  'run': _Clip(8, .5712, true),
  'attack1': _Clip(6, .3),
  'attack2': _Clip(6, .3),
  'attack3': _Clip(6, .34),
  'attack4': _Clip(6, .4),
  'attack5': _Clip(6, .65),
  'dash': _Clip(3, .25),
  'hurt': _Clip(4, .4),
  'death': _Clip(8, 1.2),
  'ult1': _Clip(8, .31416, true),
  'ult2': _Clip(10, 2.2),
  'ult3': _Clip(8, 1.1),
  'ult4': _Clip(14, 1.8),
};

class _Fx {
  _Fx(this.type, this.at, this.r, this.life, this.angle, this.vel);
  final String type;
  final ui.Offset at, vel;
  final double r, life, angle;
  double age = 0;
}

class _Timed {
  _Timed(this.wait, this.run);
  double wait;
  final void Function() run;
}

class Hero3D {
  Hero3D(this.id, {this.height = 90});
  final String id;
  bool get _ranged => id == 'ranger' || id == 'storm';
  ui.Color _tint(double a, [bool light = false]) {
    final c = const {
      'flame': [0xff7814, 0xffeb82],
      'ranger': [0x4be132, 0xebffb0],
      'shadow': [0x9b3cff, 0xf0c8ff],
      'storm': [0x2896ff, 0xdff6ff],
    }[id]![light ? 1 : 0];
    return ui.Color(
      0xff000000 | c,
    ).withValues(alpha: a.clamp(0.0, 1.0).toDouble());
  }

  double height;
  ui.Offset position = ui.Offset.zero; // موضع القدمين
  int hp = 100;
  String anim = 'idle';
  double _t = 0, _step = 0;
  double _heading = 0, _yaw = 0;
  int _combo = 0;
  int _attackSerial = 0;
  double _comboWindowRemaining = 0;
  int maxCombo = 5;
  bool _queued = false;
  int _n = 0;
  Map<String, dynamic> _anims = {};
  late Float32List _pos, _mats, _xy, _depth;
  late Int32List _col;
  late Uint8List _skin;
  late Uint16List _tri, _out, _order;
  final Float32List _bones = Float32List(144);
  final Int32List _bucket = Int32List(256);
  final List<_Fx> _fx = [];
  List<_Timed> _timers = [];
  final Random _rng = Random();

  void Function(ui.Offset center, double radius, int damage)? onHit;
  void Function(String sound)? onSound;
  void Function(int step)? onStrike;
  bool get canAct => _free;
  List<ui.Offset> Function()? targets;

  bool get isDead => anim == 'death';
  bool get isReady => _n > 0;
  int get comboStep => _combo;
  int get attackSerial => _attackSerial;
  int get comboCount =>
      anim.startsWith('attack') || _comboWindowRemaining > 0 ? _combo + 1 : 0;
  bool get _free => anim == 'idle' || anim == 'run';
  ui.Offset get aim => ui.Offset(sin(_heading), cos(_heading));

  Future<void> load([String folder = 'assets/heroes3d']) async {
    final data = await rootBundle.load('$folder/$id.bin');
    final raw = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    final bytes = raw.offsetInBytes % 4 == 0 ? raw : Uint8List.fromList(raw);
    final buf = bytes.buffer;
    final base = bytes.offsetInBytes;
    final headLength = ByteData.view(
      buf,
      base,
      bytes.lengthInBytes,
    ).getUint32(0, Endian.little);
    final head =
        jsonDecode(utf8.decode(bytes.sublist(4, 4 + headLength)))
            as Map<String, dynamic>;
    final n = head['n'] as int, t = head['t'] as int;
    _anims = head['clips'] as Map<String, dynamic>;
    var at = (4 + headLength + 3) & ~3;
    int take(int size) {
      final start = at;
      at += (size + 3) & ~3;
      return base + start;
    }

    _pos = buf.asFloat32List(take(n * 12), n * 3);
    _col = buf.asInt32List(take(n * 4), n);
    _skin = buf.asUint8List(take(n * 3), n * 3);
    _tri = buf.asUint16List(take(t * 6), t * 3);
    _mats = buf.asFloat32List(at);
    _xy = Float32List(n * 2);
    _depth = Float32List(n);
    _out = Uint16List(t * 3);
    _order = Uint16List(t);
    _n = n;
  }

  void dispose() {
    _n = 0;
  }

  void face(ui.Offset v) {
    if (v.distance > .1) _heading = atan2(v.dx, v.dy);
  }

  void _set(String name) {
    anim = name;
    _t = 0;
  }

  void _after(double s, void Function() f) => _timers.add(_Timed(s, f));

  void _add(
    String type,
    ui.Offset at,
    double r,
    double life, [
    double angle = 0,
    ui.Offset vel = ui.Offset.zero,
  ]) => _fx.add(_Fx(type, at, r, life, angle, vel));

  void _hit(ui.Offset c, double r, int damage) =>
      onHit?.call(c, r * height, damage);

  void _blast(ui.Offset at, double r) {
    onSound?.call('boom');
    _add('ring', at, r, .45);
    for (var i = 0; i < 16; i++) {
      final a = _rng.nextDouble() * pi * 2;
      _add(
        'spark',
        at,
        .06,
        .5,
        0,
        ui.Offset(cos(a), sin(a) * .6 - .5) * (height * 1.3),
      );
    }
  }

  void attack() {
    if (anim.startsWith('attack')) {
      _queued = true;
    } else if (_free) {
      if (_comboWindowRemaining > 0) {
        _combo = min(_combo + 1, maxCombo - 1);
      } else {
        _combo = 0;
      }
      _comboWindowRemaining = 0;
      _strike();
    }
  }

  void _strike() {
    final i = _combo;
    _attackSerial++;
    _queued = false;
    _set('attack${i + 1}');
    _after(const [.1, .1, .12, .15, .3][i], () {
      onStrike?.call(i);
      onSound?.call('swish');
      final c = position + aim * (height * .33);
      if (_ranged) {
        final dir = aim, start = position;
        _add(
          'shot',
          start + dir * (height * .35),
          i == 4 ? .16 : .09,
          .4,
          0,
          dir * (height * 6),
        );
        for (var k = 0; k < 4; k++) {
          final hitAt = start + dir * (height * (.6 + k * .65));
          _after(k * .09, () {
            _add('impact', hitAt, .14 + i * .025, .24, atan2(dir.dy, dir.dx));
            _hit(hitAt, .32, const [10, 12, 15, 20, 40][i]);
          });
        }
        return;
      }
      final strikeAngle = atan2(aim.dy, aim.dx);
      _add('arc', c, .45 + i * .08, .28, strikeAngle);
      _add('impact', c, .16 + i * .035, .25, strikeAngle);
      if (i == 4) _blast(c, .81);
      _hit(c, i == 4 ? .81 : .52, const [10, 12, 15, 20, 40][i]);
    });
  }

  bool dash() {
    if (!_free) return false;
    onSound?.call('swish');
    _set('dash');
    return true;
  }

  /// Stable visual effect identifiers, useful for automated coverage and
  /// debugging the 16 hero-specific ultimate presentations.
  List<String> get activeEffectTypes =>
      _fx.map((effect) => effect.type).toList(growable: false);

  bool ultimate(int n) {
    if (!_free || n < 1 || n > 4) return false;
    _queued = false;
    _set('ult$n');
    onSound?.call('charge');
    final origin = position;
    final dir = aim;
    final target = origin + dir * (height * (id == 'ranger' ? 3.8 : 2.8));
    final angle = atan2(dir.dy, dir.dx);

    // Ultimate presentation is hero-and-slot specific. Match damage/status
    // resolution remains authoritative in ArenaMatch; this layer is visual.
    switch ('$id:$n') {
      // RANGER — precision, arrows, and living forest energy.
      case 'ranger:1': // وابل النجوم
        _add('reticle', target, .58, .72);
        _add(
          'starArrow',
          target + ui.Offset(0, -height),
          .16,
          .62,
          pi / 2,
          ui.Offset(0, height * 2.8),
        );
        for (var i = 0; i < 9; i++) {
          final x = (i - 4) * height * .17;
          _after(
            i * .055,
            () => _add(
              'starArrow',
              target + ui.Offset(x, -height * (1.1 + (i % 3) * .22)),
              .16,
              .62,
              pi / 2,
              ui.Offset(0, height * 2.8),
            ),
          );
        }
        break;
      case 'ranger:2': // السهم الثاقب
        _add('reticle', target, .36, .55);
        _add(
          'piercingArrow',
          origin + dir * (height * .35),
          .22,
          .78,
          angle,
          dir * (height * 8.5),
        );
        for (var i = 0; i < 5; i++) {
          _after(
            .08 * i,
            () => _add(
              'leaf',
              origin + dir * (height * (.7 + i * .55)),
              .12,
              .48,
              angle + i * .8,
            ),
          );
        }
        break;
      case 'ranger:3': // حارس الغابة
        _add('ring', origin, 1.15, .95);
        _add('leaf', origin, .19, .9, 0);
        for (var i = 0; i < 12; i++) {
          final a = i / 12 * pi * 2;
          _after(
            i * .035,
            () => _add(
              'leaf',
              origin + ui.Offset(cos(a), sin(a) * .58) * (height * .8),
              .19,
              .9,
              a,
            ),
          );
        }
        _add('reticle', origin, .92, .85);
        break;
      case 'ranger:4': // القنص الأسطوري
        _add('snipeMark', target, .82, 1.05);
        _add(
          'piercingArrow',
          origin + dir * (height * .25),
          .34,
          .95,
          angle,
          dir * (height * 11),
        );
        _after(
          .22,
          () => _add('starArrow', target, .42, .65, angle, dir * height),
        );
        break;

      // FLAME — eruptions, falling fire, burning runes, and phoenix wings.
      case 'flame:1': // ثوران الجحيم
        _add('burnRune', origin, 1.15, 1.05);
        for (var i = 0; i < 12; i++) {
          final a = i / 12 * pi * 2;
          _after(
            i * .035,
            () => _add(
              'flame',
              origin + ui.Offset(cos(a), sin(a) * .58) * (height * .55),
              .24,
              .72,
              a,
            ),
          );
        }
        break;
      case 'flame:2': // مذنب اللهب
        _add('reticle', target, .55, .7);
        _add(
          'fireMeteor',
          target + ui.Offset(0, -height * 2.4),
          .34,
          .95,
          0,
          ui.Offset(0, height * 3.8),
        );
        _after(.58, () => _add('fireNova', target, .9, .7));
        break;
      case 'flame:3': // وسم الاحتراق
        _add('brandMark', target, .5, .95, angle);
        for (var i = 1; i <= 5; i++) {
          final p = origin + dir * (height * (.55 + i * .48));
          _after(i * .07, () => _add('burnRune', p, .34, .9, angle));
          _after(i * .07 + .12, () => _add('flame', p, .2, .62, angle));
        }
        break;
      case 'flame:4': // صحوة العنقاء
        _add('phoenixWing', origin.translate(0, -height * .25), 1.15, 1.45);
        _add('fireNova', origin, .65, 1.0);
        for (var i = 0; i < 3; i++) {
          _after(
            .28 + i * .28,
            () => _add('fireNova', origin, .55 + i * .24, .72),
          );
        }
        break;

      // SHADOW — vanishing, cross-cuts, poison, and a finishing vortex.
      case 'shadow:1': // اختفاء قاتل
        _add('shadowAfterimage', origin, .72, .9, angle);
        _add('shadowCross', target, .7, .62, angle);
        _after(.18, () => _add('shadowAfterimage', target, .62, .8, angle));
        break;
      case 'shadow:2': // تقاطع الظلال
        _add('shadowCross', origin, 1.0, .8, angle);
        _after(.12, () => _add('shadowCross', target, .88, .8, angle + pi / 2));
        for (var i = 0; i < 4; i++) {
          _after(
            i * .09,
            () => _add(
              'shadowAfterimage',
              origin + dir * (height * (.5 + i * .62)),
              .48,
              .65,
              angle,
            ),
          );
        }
        break;
      case 'shadow:3': // سم العتمة
        _add('poisonCloud', target, .92, 1.25);
        for (var i = 0; i < 8; i++) {
          final a = i / 8 * pi * 2;
          _after(
            i * .055,
            () => _add(
              'poisonCloud',
              target + ui.Offset(cos(a), sin(a) * .55) * (height * .42),
              .34,
              .82,
            ),
          );
        }
        break;
      case 'shadow:4': // حكم الظلام
        _add('darkVortex', target, 1.12, 1.35);
        _add('shadowCross', target, 1.0, .95, angle);
        _after(.3, () => _add('darkVortex', target, .62, .85, -angle));
        break;

      // STORM — targeted lightning, chained strikes, a control field, and a
      // full-area thunderstorm.
      case 'storm:1': // صاعقة السماء
        _add('lightningBolt', target, .42, .72, angle);
        _add('stormField', target, .48, .62);
        break;
      case 'storm:2': // سلسلة الرعد
        final foes = targets?.call() ?? const <ui.Offset>[];
        final points = foes.isEmpty
            ? List<ui.Offset>.generate(
                5,
                (i) => origin + dir * (height * (1.2 + i * .62)),
              )
            : foes.take(5).toList(growable: false);
        var previous = origin;
        for (var i = 0; i < points.length; i++) {
          final next = points[i];
          final from = previous;
          _after(
            i * .12,
            () => _add('chainArc', from, .18, .42, 0, next - from),
          );
          previous = next;
        }
        break;
      case 'storm:3': // حقل العاصفة
        _add('stormField', target, 1.12, 1.25);
        for (var i = 0; i < 6; i++) {
          final a = i / 6 * pi * 2;
          _after(
            i * .09,
            () => _add(
              'lightningBolt',
              target + ui.Offset(cos(a), sin(a) * .55) * (height * .68),
              .22,
              .62,
              a,
            ),
          );
        }
        break;
      case 'storm:4': // طوفان البرق
        _add('stormField', origin, 1.3, 1.35);
        for (var i = 0; i < 14; i++) {
          final a = i / 14 * pi * 2;
          final p = origin + ui.Offset(cos(a), sin(a) * .58) * (height * .9);
          _after(i * .045, () => _add('thunderPillar', p, .28, .82, a));
        }
        break;
    }
    return true;
  }

  void hurt(int damage) {
    if (isDead) return;
    hp = max(0, hp - damage);
    _timers.clear();
    _queued = false;
    onSound?.call(hp > 0 ? 'hurt' : 'death');
    if (hp > 0) {
      onSound?.call('hit');
    }
    _set(hp > 0 ? 'hurt' : 'death');
  }

  void revive([int health = 100]) {
    hp = health;
    _timers.clear();
    _set('idle');
  }

  void update(double dt, [ui.Offset move = ui.Offset.zero]) {
    _t += dt;
    if (_comboWindowRemaining > 0 && !anim.startsWith('attack')) {
      _comboWindowRemaining = max(0, _comboWindowRemaining - dt);
      if (_comboWindowRemaining == 0) _combo = 0;
    }
    _yaw +=
        atan2(sin(_heading - _yaw), cos(_heading - _yaw)) * (1 - exp(-dt * 14));
    final moving = move.distance > .15;
    final m = move.distance > 1 ? move / move.distance : move;
    if (_free || anim == 'ult1') {
      if (moving) position += m * (height * 1.05 * dt);
      if (_free) {
        if (moving) face(move);
        final next = moving ? 'run' : 'idle';
        if (next != anim) _set(next);
        if (moving) {
          _step += dt;
          if (_step > .285) {
            _step = 0;
            onSound?.call('step');
          }
        }
      }
    }
    if (anim == 'dash') position += aim * (height * 3.6 * dt);
    if (anim.startsWith('attack') && _t < .12)
      position += aim * (height * .85 * dt);
    final pending = _timers;
    _timers = [];

    // Existing effects span the full frame. Effects spawned by a timer only
    // exist after that timer fires, so age them by the remaining frame time,
    // not by the entire delta. This keeps short hit flashes visible during
    // slow frames instead of deleting them immediately.
    for (final effect in _fx) {
      effect.age += dt;
    }
    for (final timer in pending) {
      timer.wait -= dt;
      if (timer.wait <= 0) {
        final firstNewEffect = _fx.length;
        timer.run();
        final remainingFrame = max(0.0, -timer.wait);
        for (var i = firstNewEffect; i < _fx.length; i++) {
          _fx[i].age += remainingFrame;
        }
      } else {
        _timers.add(timer);
      }
    }
    _fx.removeWhere((effect) => effect.age >= effect.life);
    final clip = _clips[anim]!;
    final end = anim == 'ult1'
        ? 2.0
        : (clip.loop || isDead ? double.infinity : clip.secs);
    if (_t >= end) {
      if (anim.startsWith('attack') && _queued && _combo < maxCombo - 1) {
        _combo++;
        _strike();
      } else {
        _queued = false;
        if (_combo >= maxCombo - 1) {
          _combo = 0;
          _comboWindowRemaining = 0;
        } else {
          // A short, forgiving link window lets deliberate taps chain hits.
          _comboWindowRemaining = .72;
        }
        _set('idle');
      }
    }
  }

  void paint(ui.Canvas canvas) {
    if (!isReady) return;
    final clip = _clips[anim]!;
    final range = _anims[anim] as List<dynamic>;
    final start = range[0] as int, count = range[1] as int;
    var u = _t / clip.secs;
    u = clip.loop ? u % 1 : u.clamp(0.0, 1.0).toDouble();
    final f = u * (clip.loop ? count : count - 1);
    final i0 = min(f.floor(), count - 1);
    final i1 = clip.loop ? (i0 + 1) % count : min(i0 + 1, count - 1);
    final w = f - i0;
    for (var k = 0; k < 144; k++) {
      final x = _mats[(start + i0) * 144 + k];
      _bones[k] = x + (_mats[(start + i1) * 144 + k] - x) * w;
    }
    final cy = cos(_yaw), sy = sin(_yaw), cp = cos(.3), sp = sin(.3);
    for (var v = 0; v < _n; v++) {
      final px = _pos[v * 3], py = _pos[v * 3 + 1], pz = _pos[v * 3 + 2];
      final a = _skin[v * 3] * 12, b = _skin[v * 3 + 1] * 12;
      final q = _skin[v * 3 + 2] / 255;
      double row(int r) {
        final m =
            _bones[a + r] * px +
            _bones[a + 3 + r] * py +
            _bones[a + 6 + r] * pz +
            _bones[a + 9 + r];
        final o =
            _bones[b + r] * px +
            _bones[b + 3 + r] * py +
            _bones[b + 6 + r] * pz +
            _bones[b + 9 + r];
        return m + (o - m) * q;
      }

      final x = row(0), y = row(1), z = row(2);
      final rx = cy * x + sy * z, rz = cy * z - sy * x;
      _xy[v * 2] = position.dx + rx * height;
      _xy[v * 2 + 1] = position.dy - (cp * y - sp * rz) * height;
      _depth[v] = sp * y + cp * rz;
    }
    // back-face culling + bucket depth sort (far to near)
    _bucket.fillRange(0, 256, 0);
    final keys = _order;
    final total = _tri.length ~/ 3;
    for (var t = 0; t < total; t++) {
      final a = _tri[t * 3], b = _tri[t * 3 + 1], c = _tri[t * 3 + 2];
      final area =
          (_xy[b * 2] - _xy[a * 2]) * (_xy[c * 2 + 1] - _xy[a * 2 + 1]) -
          (_xy[b * 2 + 1] - _xy[a * 2 + 1]) * (_xy[c * 2] - _xy[a * 2]);
      if (area >= 0) {
        keys[t] = 65535;
        continue;
      }
      final d = (((_depth[a] + _depth[b] + _depth[c]) / 3 + 1.6) * 80)
          .toInt()
          .clamp(0, 255)
          .toInt();
      keys[t] = d;
      _bucket[d]++;
    }
    var sum = 0;
    for (var k = 0; k < 256; k++) {
      final c = _bucket[k];
      _bucket[k] = sum;
      sum += c;
    }
    for (var t = 0; t < total; t++) {
      final d = keys[t];
      if (d == 65535) continue;
      final o = _bucket[d]++ * 3;
      _out[o] = _tri[t * 3];
      _out[o + 1] = _tri[t * 3 + 1];
      _out[o + 2] = _tri[t * 3 + 2];
    }
    canvas.drawOval(
      ui.Rect.fromCenter(
        center: position,
        width: height * .6,
        height: height * .16,
      ),
      ui.Paint()..color = const ui.Color(0x66000000),
    );
    final mesh = ui.Vertices.raw(
      ui.VertexMode.triangles,
      _xy,
      colors: _col,
      indices: Uint16List.sublistView(_out, 0, sum * 3),
    );
    canvas.drawVertices(
      mesh,
      ui.BlendMode.modulate,
      ui.Paint()..color = const ui.Color(0xffffffff),
    );
    mesh.dispose();
    paintCombatEffects(canvas);
  }

  /// Paints only combat effects, allowing them to remain visible over the
  /// production 3D renderer without drawing a duplicate 2D hero mesh.
  void paintCombatEffects(ui.Canvas canvas) {
    for (final fx in _fx) {
      _paintFx(canvas, fx);
    }
  }

  bool _paintUltimateFx(ui.Canvas canvas, _Fx f, double u, double r) {
    final fade = (1 - u).clamp(0.0, 1.0).toDouble();
    final center = f.at + f.vel * f.age;
    final p = ui.Paint()
      ..blendMode = ui.BlendMode.plus
      ..color = _tint(fade)
      ..strokeCap = ui.StrokeCap.round
      ..strokeJoin = ui.StrokeJoin.round;
    final light = ui.Paint()
      ..blendMode = ui.BlendMode.plus
      ..color = _tint(fade, true)
      ..strokeCap = ui.StrokeCap.round
      ..strokeJoin = ui.StrokeJoin.round;

    switch (f.type) {
      case 'starArrow':
      case 'piercingArrow':
        final d = ui.Offset(cos(f.angle), sin(f.angle));
        final length = f.type == 'piercingArrow' ? r * 2.8 : r * 1.8;
        final tail = center - d * length;
        p.strokeWidth = f.type == 'piercingArrow'
            ? height * .105
            : height * .065;
        canvas.drawLine(tail, center, p);
        final wing =
            ui.Offset(-d.dy, d.dx) *
            (f.type == 'piercingArrow' ? height * .16 : height * .11);
        final head = ui.Path()
          ..moveTo(center.dx, center.dy)
          ..lineTo(
            center.dx - d.dx * height * .22 + wing.dx,
            center.dy - d.dy * height * .22 + wing.dy,
          )
          ..lineTo(
            center.dx - d.dx * height * .12,
            center.dy - d.dy * height * .12,
          )
          ..lineTo(
            center.dx - d.dx * height * .22 - wing.dx,
            center.dy - d.dy * height * .22 - wing.dy,
          );
        canvas.drawPath(
          head,
          light
            ..style = ui.PaintingStyle.stroke
            ..strokeWidth = height * .045,
        );
        canvas.drawCircle(center, height * .055, light);
        return true;
      case 'leaf':
        canvas.save();
        canvas.translate(center.dx, center.dy);
        canvas.rotate(f.angle + u * 2.4);
        final leaf = ui.Path()
          ..moveTo(0, -r)
          ..quadraticBezierTo(r * 1.05, -r * .35, 0, r)
          ..quadraticBezierTo(-r * 1.05, -r * .35, 0, -r)
          ..close();
        canvas.drawPath(leaf, p);
        canvas.drawLine(
          ui.Offset.zero,
          ui.Offset(0, r * .78),
          light..strokeWidth = 1.6,
        );
        canvas.restore();
        return true;
      case 'brandMark':
        p
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = height * .055;
        canvas.drawCircle(f.at, r * (.72 + .12 * sin(u * pi)), p);
        final brand = ui.Path()
          ..moveTo(f.at.dx, f.at.dy - r * .62)
          ..lineTo(f.at.dx + r * .34, f.at.dy + r * .32)
          ..lineTo(f.at.dx, f.at.dy + r * .12)
          ..lineTo(f.at.dx - r * .34, f.at.dy + r * .32)
          ..close();
        canvas.drawPath(brand, light);
        return true;
      case 'snipeMark':
        p
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = height * .045;
        canvas.drawCircle(center, r * (.45 + u * .55), p);
        canvas.drawCircle(center, r * .12, light);
        for (var i = 0; i < 4; i++) {
          final a = i * pi / 2 + pi / 4;
          final d = ui.Offset(cos(a), sin(a) * .58);
          canvas.drawLine(center + d * (r * .62), center + d * r, light);
        }
        return true;
      case 'reticle':
        p
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = height * .035;
        canvas.drawCircle(center, r * (.45 + u * .55), p);
        canvas.drawCircle(center, r * (.2 + u * .2), light);
        final gap = r * .22;
        canvas.drawLine(
          center.translate(-r * .85, 0),
          center.translate(-gap, 0),
          p,
        );
        canvas.drawLine(
          center.translate(gap, 0),
          center.translate(r * .85, 0),
          p,
        );
        canvas.drawLine(
          center.translate(0, -r * .85),
          center.translate(0, -gap),
          p,
        );
        canvas.drawLine(
          center.translate(0, gap),
          center.translate(0, r * .85),
          p,
        );
        return true;
      case 'flame':
      case 'fireMeteor':
        final meteor = f.type == 'fireMeteor';
        final base = meteor ? center : f.at;
        if (meteor) {
          p.strokeWidth = height * .16;
          canvas.drawLine(
            base.translate(-r * .2, -r * .5),
            base.translate(0, r * 1.2),
            p,
          );
        }
        final flamePath = ui.Path()
          ..moveTo(base.dx - r * .65, base.dy + r * .45)
          ..quadraticBezierTo(
            base.dx - r * .3,
            base.dy - r * .15,
            base.dx - r * .18,
            base.dy - r * 1.05,
          )
          ..quadraticBezierTo(
            base.dx + r * .05,
            base.dy - r * .62,
            base.dx + r * .18,
            base.dy - r * 1.35,
          )
          ..quadraticBezierTo(
            base.dx + r * .9,
            base.dy - r * .3,
            base.dx + r * .65,
            base.dy + r * .45,
          )
          ..close();
        canvas.drawPath(flamePath, p);
        canvas.drawOval(
          ui.Rect.fromCenter(
            center: base.translate(0, r * .15),
            width: r * .65,
            height: r * .45,
          ),
          light,
        );
        return true;
      case 'burnRune':
        p
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = height * .045;
        canvas.drawCircle(f.at, r * (.7 + .2 * sin(u * pi)), p);
        final path = ui.Path();
        for (var i = 0; i < 8; i++) {
          final a = i / 8 * pi * 2 + f.angle;
          final point = f.at + ui.Offset(cos(a), sin(a) * .6) * r;
          if (i == 0) {
            path.moveTo(point.dx, point.dy);
          } else {
            path.lineTo(point.dx, point.dy);
          }
        }
        path.close();
        canvas.drawPath(path, light);
        canvas.drawCircle(f.at, r * .18, p);
        return true;
      case 'phoenixWing':
        p
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = height * .09 * fade + 1;
        final spread = r * (.45 + u * .65);
        final left = ui.Path()
          ..moveTo(f.at.dx, f.at.dy)
          ..cubicTo(
            f.at.dx - spread * .3,
            f.at.dy - r,
            f.at.dx - spread,
            f.at.dy - r * .8,
            f.at.dx - spread * 1.15,
            f.at.dy - r * .15,
          );
        final right = ui.Path()
          ..moveTo(f.at.dx, f.at.dy)
          ..cubicTo(
            f.at.dx + spread * .3,
            f.at.dy - r,
            f.at.dx + spread,
            f.at.dy - r * .8,
            f.at.dx + spread * 1.15,
            f.at.dy - r * .15,
          );
        canvas.drawPath(left, p);
        canvas.drawPath(right, light);
        canvas.drawCircle(f.at.translate(0, -r * .2), r * .16, light);
        return true;
      case 'fireNova':
        p
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = height * .08 * fade + 1;
        canvas.drawCircle(f.at, r * (.2 + u), p);
        for (var i = 0; i < 12; i++) {
          final a = i / 12 * pi * 2;
          final d = ui.Offset(cos(a), sin(a) * .58);
          canvas.drawLine(
            f.at + d * (r * .3),
            f.at + d * (r * (1 + u * .3)),
            light,
          );
        }
        return true;
      case 'shadowAfterimage':
        p
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = height * .075;
        final body = ui.Rect.fromCenter(
          center: f.at.translate(0, -height * .48),
          width: height * (.36 + u * .1),
          height: height * 1.05,
        );
        canvas.drawOval(body, p);
        canvas.drawOval(body.deflate(height * .11), light);
        canvas.drawLine(body.topCenter, body.bottomCenter, p);
        return true;
      case 'shadowCross':
        canvas.save();
        canvas.translate(f.at.dx, f.at.dy - height * .45);
        canvas.rotate(f.angle);
        p
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = height * .12 * fade + 1;
        canvas.drawLine(ui.Offset(-r, -r * .55), ui.Offset(r, r * .55), p);
        canvas.drawLine(ui.Offset(-r, r * .55), ui.Offset(r, -r * .55), light);
        canvas.restore();
        return true;
      case 'poisonCloud':
        p
          ..style = ui.PaintingStyle.fill
          ..color = _tint(fade * .55);
        for (var i = 0; i < 5; i++) {
          final a = i / 5 * pi * 2 + u;
          final c = f.at + ui.Offset(cos(a), sin(a) * .45) * r * .42;
          canvas.drawCircle(c, r * (.24 + .06 * sin(u * pi + i)), p);
        }
        p
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = height * .025;
        canvas.drawCircle(f.at, r * (.55 + u * .25), light);
        return true;
      case 'darkVortex':
        p
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = height * .085 * fade + 1;
        for (var i = 0; i < 4; i++) {
          final box = ui.Rect.fromCenter(
            center: f.at,
            width: r * (1.9 - i * .34),
            height: r * (1.1 - i * .2),
          );
          canvas.drawArc(
            box,
            u * 5 + i * pi / 2,
            pi * 1.35,
            false,
            i.isEven ? p : light,
          );
        }
        canvas.drawCircle(f.at, r * .12, light);
        return true;
      case 'lightningBolt':
      case 'chainArc':
      case 'thunderPillar':
        final start = f.type == 'thunderPillar'
            ? f.at.translate(0, -height * 1.2)
            : f.at;
        final end = f.type == 'chainArc'
            ? f.at + f.vel
            : f.type == 'thunderPillar'
            ? f.at.translate(0, height * .25)
            : f.at.translate(f.vel.dx == 0 ? 0 : f.vel.dx * .08, height * .9);
        final path = ui.Path()..moveTo(start.dx, start.dy);
        final segments = f.type == 'chainArc' ? 6 : 5;
        for (var i = 1; i <= segments; i++) {
          final t = i / segments;
          final point = ui.Offset(
            start.dx +
                (end.dx - start.dx) * t +
                (i == segments ? 0 : sin(i * 7.1 + f.angle) * height * .12),
            start.dy + (end.dy - start.dy) * t,
          );
          path.lineTo(point.dx, point.dy);
        }
        p
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth =
              height * (f.type == 'chainArc' ? .055 : .09) * fade + 1;
        canvas.drawPath(path, p);
        canvas.drawPath(path, light..strokeWidth = height * .025);
        if (f.type == 'thunderPillar') {
          canvas.drawCircle(
            f.at,
            r * (.45 + u * .2),
            light..style = ui.PaintingStyle.stroke,
          );
        }
        return true;
      case 'stormField':
        p
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = height * .055 * fade + 1;
        canvas.drawOval(
          ui.Rect.fromCenter(
            center: f.at,
            width: r * (1.2 + u * .9),
            height: r * (.65 + u * .5),
          ),
          p,
        );
        for (var i = 0; i < 4; i++) {
          final a = i / 4 * pi * 2 + u * 2;
          final d = ui.Offset(cos(a), sin(a) * .55);
          canvas.drawLine(f.at + d * r * .25, f.at + d * r, light);
        }
        return true;
    }
    return false;
  }

  void _paintFx(ui.Canvas canvas, _Fx f) {
    final u = (f.age / f.life).clamp(0.0, 1.0).toDouble();
    final r = f.r * height;
    if (_paintUltimateFx(canvas, f, u, r)) return;
    final p = ui.Paint()
      ..blendMode = ui.BlendMode.plus
      ..color = _tint(1 - u * u);
    if (f.type == 'ring') {
      p
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = height * .07 * (1 - u) + 1;
      canvas.drawOval(
        ui.Rect.fromCenter(
          center: f.at,
          width: r * 2 * (.2 + u),
          height: r * .8 * (.2 + u),
        ),
        p,
      );
    } else if (f.type == 'arc') {
      final box = ui.Rect.fromCircle(
        center: f.at.translate(0, -height * .38),
        radius: r,
      );
      p
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = height * .12 * (1 - u * .6);
      canvas.drawArc(box, f.angle - 1.5 + u, 2 + u * .6, false, p);
      p
        ..color = _tint(1 - u, true)
        ..strokeWidth = height * .03;
      canvas.drawArc(box, f.angle - 1.5 + u, 2 + u * .6, false, p);
    } else if (f.type == 'impact') {
      final center = f.at.translate(0, -height * .38);
      final light = ui.Paint()
        ..blendMode = ui.BlendMode.plus
        ..color = _tint((1 - u) * .95, true)
        ..style = ui.PaintingStyle.stroke
        ..strokeCap = ui.StrokeCap.round
        ..strokeWidth = height * .025 * (1 - u) + 1;
      p
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = height * .045 * (1 - u) + 1;
      canvas.drawCircle(center, r * (.22 + u * .38), p);
      for (var ray = 0; ray < 8; ray++) {
        final a = f.angle + ray * pi / 4;
        final direction = ui.Offset(cos(a), sin(a) * .62);
        canvas.drawLine(
          center + direction * (r * .16),
          center + direction * (r * (.48 + u * .32)),
          ray.isEven ? light : p,
        );
      }
    } else if (f.type == 'spark') {
      canvas.drawCircle(f.at + f.vel * f.age, r * (1 - u), p);
    } else if (f.type == 'shot') {
      final head = f.at + f.vel * f.age;
      if (id == 'ranger') {
        p
          ..strokeWidth = r * .4
          ..strokeCap = ui.StrokeCap.round;
        canvas.drawLine(
          (head - f.vel * .07).translate(0, -height * .45),
          head.translate(0, -height * .45),
          p,
        );
      }
      canvas.drawCircle(
        head.translate(0, -height * .45),
        r * (id == 'storm' ? 1 : .35),
        p,
      );
    } else if (f.type == 'meteor' && id != 'flame') {
      final at = f.at.translate(0, -height * 2 * (1 - u));
      final path = ui.Path()..moveTo(at.dx, at.dy);
      for (var k = 1; k <= 5; k++) {
        path.lineTo(
          at.dx + (id == 'storm' ? (k.isOdd ? 1 : -1) * height * .09 : 0),
          at.dy - height * .18 * k,
        );
      }
      p
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = height * (id == 'shadow' ? .07 : .035);
      canvas.drawPath(path, p);
    } else {
      final meteor = f.type == 'meteor';
      final at = f.at.translate(0, meteor ? -height * 2 * (1 - u) : 0);
      final tall = meteor ? height * .6 : height * 1.05 * sin(u * pi);
      final path = ui.Path()
        ..moveTo(at.dx - r, at.dy)
        ..lineTo(at.dx + (meteor ? height * .3 : 0), at.dy - tall)
        ..lineTo(at.dx + r, at.dy)
        ..close();
      canvas.drawPath(path, p);
      canvas.drawCircle(at, r, p);
    }
  }
}
