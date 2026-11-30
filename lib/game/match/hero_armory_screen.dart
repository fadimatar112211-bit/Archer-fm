import 'package:flutter/material.dart';

import '../heroes/hero_roster.dart';
import '../../hero/hero_catalog.dart';

class HeroArmoryScreen extends StatefulWidget {
  const HeroArmoryScreen({super.key});
  @override
  State<HeroArmoryScreen> createState() => _HeroArmoryScreenState();
}

class _HeroArmoryScreenState extends State<HeroArmoryScreen> {
  HeroCombatDefinition _hero = archerFmHeroes.first;
  String _rangeLabel(HeroWeaponRange range) => switch (range) {
    HeroWeaponRange.melee => 'قتال قريب',
    HeroWeaponRange.reach => 'مدى متوسط',
    HeroWeaponRange.ranged => 'قتال بعيد',
  };

  @override
  Widget build(BuildContext context) {
    final visual = heroCatalog.firstWhere(
      (h) => h.id == _hero.id,
      orElse: () => heroCatalog.first,
    );
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFF101A18),
        appBar: AppBar(
          backgroundColor: const Color(0xFF172720),
          foregroundColor: Colors.white,
          title: const Text('ترسانة الأبطال'),
          centerTitle: true,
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
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: visual.theme.accent.withValues(alpha: .45),
                        ),
                        gradient: LinearGradient(
                          colors: [
                            visual.theme.stageMid,
                            const Color(0xFF101A18),
                          ],
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 58,
                            height: 58,
                            decoration: BoxDecoration(
                              color: visual.theme.accent.withValues(alpha: .15),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: visual.theme.accent.withValues(
                                  alpha: .5,
                                ),
                              ),
                            ),
                            child: Icon(
                              visual.icon,
                              color: visual.theme.accent,
                              size: 31,
                            ),
                          ),
                          const SizedBox(width: 13),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _hero.nameAr,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 21,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                Text(
                                  _hero.roleAr,
                                  style: const TextStyle(color: Colors.white70),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.auto_awesome,
                            color: Color(0xFFFFD477),
                            size: 27,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final hero in archerFmHeroes)
                          ChoiceChip(
                            label: Text(hero.nameAr),
                            selected: _hero.id == hero.id,
                            selectedColor: heroCatalog
                                .firstWhere(
                                  (h) => h.id == hero.id,
                                  orElse: () => heroCatalog.first,
                                )
                                .theme
                                .accent
                                .withValues(alpha: .28),
                            onSelected: (_) => setState(() => _hero = hero),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _stat(
                          Icons.favorite,
                          'الصحة الأساسية: ' + _hero.baseHealth.toString(),
                        ),
                        _stat(
                          Icons.speed,
                          'سرعة الحركة: ' + _hero.moveSpeed.toStringAsFixed(2),
                        ),
                        _stat(
                          Icons.gps_fixed,
                          'مدى الهجوم: ' + _hero.attackRange.toStringAsFixed(1),
                        ),
                        _stat(Icons.stars, 'المستوى الأقصى: 40'),
                      ],
                    ),
                    const SizedBox(height: 17),
                    _sectionTitle('أسلحة البطل', 'ثلاثة أسلحة بتكتيكات مختلفة'),
                    const SizedBox(height: 8),
                    for (var i = 0; i < _hero.weapons.length; i++)
                      _weaponCard(i, visual),
                    const SizedBox(height: 17),
                    _sectionTitle(
                      'الضربات الخاصة',
                      'تُفتح عند المستويات 1 و10 و20 و30',
                    ),
                    const SizedBox(height: 8),
                    for (final ultimate in _hero.ultimates)
                      Card(
                        color: const Color(0xDD1B2A25),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                          side: BorderSide(
                            color: visual.theme.accent.withValues(alpha: .18),
                          ),
                        ),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: visual.theme.accent.withValues(
                              alpha: .16,
                            ),
                            child: Icon(
                              Icons.auto_awesome,
                              color: visual.theme.accent,
                            ),
                          ),
                          title: Text(
                            ultimate.nameAr,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          subtitle: Text(ultimate.descriptionAr),
                          trailing: _unlockBadge(ultimate.unlockLevel),
                        ),
                      ),
                    const SizedBox(height: 8),
                    const Card(
                      color: Color(0xDD1B2A25),
                      child: ListTile(
                        leading: Icon(
                          Icons.info_outline,
                          color: Color(0xFFFFD477),
                        ),
                        title: Text('الكومبو منفصل عن الألتميت'),
                        subtitle: Text(
                          'خمس ضربات متتابعة بنظام الكومبو، والضربات الخاصة الأربع نظام مستقل.',
                        ),
                      ),
                    ),
                    const Card(
                      color: Color(0xDD1B2A25),
                      child: ListTile(
                        leading: Icon(
                          Icons.lock_outline,
                          color: Colors.white60,
                        ),
                        title: Text('الفتح والتطوير'),
                        subtitle: Text(
                          'الكتالوج للعرض فقط. لا توجد أزرار شراء وهمية؛ عمليات الشراء تحتاج تحققاً وحفظاً من الخادم.',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _stat(IconData icon, String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
    decoration: BoxDecoration(
      color: Colors.black26,
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: Colors.white10),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: const Color(0xFFFFD477), size: 16),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );

  Widget _sectionTitle(String title, String subtitle) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 11, color: Colors.white60),
            ),
          ],
        ),
      ),
      const Icon(Icons.auto_awesome, color: Color(0xFFFFD477)),
    ],
  );

  Widget _weaponCard(int index, HeroDefinition visual) {
    final weapon = _hero.weapons[index];
    return Card(
      color: const Color(0xDD1B2A25),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: BorderSide(color: visual.theme.accent.withValues(alpha: .2)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            Container(
              width: 43,
              height: 43,
              decoration: BoxDecoration(
                color: visual.theme.accent.withValues(alpha: .14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Text(
                  (index + 1).toString(),
                  style: TextStyle(
                    color: visual.theme.accent,
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    weapon.nameAr,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 15,
                    ),
                  ),
                  Text(
                    _rangeLabel(weapon.range) +
                        ' · تبريد ' +
                        (weapon.cooldownMs / 1000).toStringAsFixed(2) +
                        ' ث',
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                  Text(
                    weapon.descriptionAr,
                    style: const TextStyle(color: Colors.white60, fontSize: 11),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Chip(
              label: Text(index == 0 ? 'الأساسي' : 'يتطلب فتحاً'),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ),
    );
  }

  Widget _unlockBadge(int level) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
    decoration: BoxDecoration(
      color: const Color(0xFFFFD477).withValues(alpha: .14),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFFFD477).withValues(alpha: .35)),
    ),
    child: Text(
      'مستوى ' + level.toString(),
      style: const TextStyle(
        color: Color(0xFFFFD477),
        fontWeight: FontWeight.w900,
        fontSize: 11,
      ),
    ),
  );
}
