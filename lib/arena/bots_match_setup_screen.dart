import 'package:flutter/material.dart';

import '../game/inventory/equipment.dart';
import '../game/inventory/inventory_controller.dart';
import '../hero/hero_assets.dart';
import '../monsters/monster_models.dart';
import 'arena_economy.dart';
import '../hero/hero_catalog.dart';
import 'arena_match.dart';
import 'arena_map.dart';
import 'arena_screen.dart';

/// Pre-match screen for a local practice match against three bots.
///
/// The player picks one hero for the whole match and one of the plan's
/// match lengths (10, 20, 30, 45 or 60 minutes).
class BotsMatchSetupScreen extends StatefulWidget {
  const BotsMatchSetupScreen({super.key, this.loaderFactory});

  final HeroLoaderFactory? loaderFactory;

  @override
  State<BotsMatchSetupScreen> createState() => _BotsMatchSetupScreenState();
}

class _BotsMatchSetupScreenState extends State<BotsMatchSetupScreen> {
  String _heroId = heroCatalog.first.id;
  int _minutes = ArenaMatch.allowedDurationsMinutes.first;
  final Map<MonsterType, int> _army = Map.of(ArenaBalance.defaultArmy);

  int get _armyTotal => _army.values.fold(0, (a, b) => a + b);

  void _changeArmy(MonsterType type, int delta) {
    final next = (_army[type] ?? 0) + delta;
    if (next < 0) return;
    if (delta > 0 && _armyTotal >= ArenaBalance.startingArmySize) return;
    setState(() => _army[type] = next);
  }

  Future<void> _start() async {
    var gearHealth = 0;
    var gearAttack = 0;
    var heroLevel = 1;
    var carryBonus = 0;
    var monsterLevels = <MonsterType, int>{};
    String? weaponId;
    try {
      final inv = await InventoryController.instance.load();
      gearHealth = inv.heroGearHealth(_heroId);
      gearAttack = inv.heroGearAttack(_heroId);
      heroLevel = inv.heroLevel(_heroId);
      weaponId = inv.equippedItem(_heroId, EquipmentSlot.weapon)?.templateId;
      carryBonus = inv.carryBonus;
      monsterLevels = {
        for (final t in MonsterType.values) t: inv.monsterLevel(t.name),
      };
    } catch (error) {
      debugPrint('Gear unavailable, starting without bonuses: $error');
    }
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => ArenaScreen(
          loaderFactory: widget.loaderFactory,
          localHeroId: _heroId,
          matchDuration: Duration(minutes: _minutes),
          gearHealth: gearHealth,
          gearAttack: gearAttack,
          army: Map.of(_army),
          heroLevel: heroLevel,
          weaponId: weaponId,
          carryBonus: carryBonus,
          monsterLevels: monsterLevels,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: const Color(0xFF172720),
          foregroundColor: Colors.white,
          centerTitle: true,
          title: const Text('تجهيز المباراة'),
        ),
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF203A30), Color(0xFF101A18)],
            ),
          ),
          child: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: const LinearGradient(
                      colors: [Color(0xFF344A35), Color(0xFF192923)],
                    ),
                    border: Border.all(
                      color: const Color(0xFFFFD477).withValues(alpha: .35),
                    ),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.castle, color: Color(0xFFFFD477), size: 38),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'جهّز فريقك',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              'اختر بطلك والمدة وتوزيع جيشك قبل دخول الساحة.',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: Colors.black26,
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'ساحة المعركة · أربع بيئات',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 9),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: [
                          for (final biome in ArenaBiome.values)
                            Chip(
                              avatar: CircleAvatar(
                                backgroundColor: Color(biome.ground.$1),
                                radius: 9,
                              ),
                              label: Text(
                                biome.nameAr,
                                style: const TextStyle(color: Colors.white),
                              ),
                              backgroundColor: const Color(0xFF24362E),
                              side: BorderSide(
                                color: Color(
                                  biome.ground.$2,
                                ).withValues(alpha: .5),
                              ),
                            ),
                        ],
                      ),
                      const Text(
                        'الخريطة تجمع الغابة والصحراء والثلج والمنطقة البركانية ضمن ساحة واحدة.',
                        style: TextStyle(color: Colors.white60, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 15),
                const Text(
                  'اختر بطلك',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final hero in heroCatalog)
                      ChoiceChip(
                        key: ValueKey('bots-hero-${hero.id}'),
                        selected: _heroId == hero.id,
                        selectedColor: hero.theme.accentSoft,
                        avatar: CircleAvatar(
                          backgroundColor: hero.theme.accent,
                        ),
                        label: Text('${hero.nameAr} · ${hero.roleAr}'),
                        onSelected: (_) => setState(() => _heroId = hero.id),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                // Plan: the pre-match screen shows all four heroes and names.
                Text(
                  'اللاعبون في المباراة',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 6),
                Wrap(
                  key: const ValueKey('bots-players'),
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final (i, hero) in [
                      heroCatalog.firstWhere((h) => h.id == _heroId),
                      ...heroCatalog.where((h) => h.id != _heroId),
                    ].indexed)
                      Chip(
                        avatar: CircleAvatar(
                          backgroundColor: hero.theme.accent,
                        ),
                        label: Text(
                          '${i == 0 ? 'أنت' : 'بوت ${i + 1}'} · ${hero.nameAr}',
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                const Text(
                  'مدة المباراة',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  children: [
                    for (final m in ArenaMatch.allowedDurationsMinutes)
                      ChoiceChip(
                        key: ValueKey('bots-duration-$m'),
                        selected: _minutes == m,
                        label: Text('$m دقيقة'),
                        onSelected: (_) => setState(() => _minutes = m),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  'الجيش المجاني ($_armyTotal / ${ArenaBalance.startingArmySize})',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                for (final type in MonsterType.values)
                  Row(
                    children: [
                      Expanded(child: Text(ArenaScreen.monsterNamesAr[type]!)),
                      IconButton(
                        key: ValueKey('army-minus-${type.name}'),
                        onPressed: () => _changeArmy(type, -1),
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                      SizedBox(
                        width: 28,
                        child: Text(
                          '${_army[type] ?? 0}',
                          key: ValueKey('army-count-${type.name}'),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      IconButton(
                        key: ValueKey('army-plus-${type.name}'),
                        onPressed: () => _changeArmy(type, 1),
                        icon: const Icon(Icons.add_circle_outline),
                      ),
                    ],
                  ),
                const SizedBox(height: 12),
                const Text(
                  'الفوز: آخر لاعب يملك بلورات، أو صاحب أعلى نقاط عند انتهاء الوقت '
                  '(وعند التعادل الأكثر بلورات).',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  key: const ValueKey('bots-start'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFFFD477),
                    foregroundColor: const Color(0xFF241A08),
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                    ),
                  ),
                  onPressed: _armyTotal == ArenaBalance.startingArmySize
                      ? _start
                      : null,
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('ابدأ المباراة'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
