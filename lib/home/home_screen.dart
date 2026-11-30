import 'package:flutter/material.dart';

import '../arena/bots_match_setup_screen.dart';
import '../game/match/match_loadout_screen.dart';
import '../game/audio/game_audio.dart';
import '../game/controls/control_layout.dart';
import '../game/settings/graphics_quality.dart';
import '../game/feedback/game_feedback_preferences.dart';
import '../game/match/hero_armory_screen.dart';
import '../game/auth/player_account_screen.dart';
import '../game/auth/supabase_account_service.dart';
import '../hero/hero_assets.dart';
import '../hero/hero_catalog.dart';
import '../hero/hero_viewer_screen.dart';
import '../game/inventory/chests_screen.dart';
import '../game/inventory/equipment_screen.dart';
import '../game/inventory/inventory_controller.dart';
import '../game/inventory/monster_roster_screen.dart';
import '../game/social/friends_screen.dart';
import '../game/social/matchmaking_screen.dart';

const _gold = Color(0xFFFFD477);
const _ink = Color(0xFF101A18);

class ArcherFmHomeScreen extends StatefulWidget {
  const ArcherFmHomeScreen({
    super.key,
    required this.loaderFactory,
    this.accountService,
  });
  final HeroLoaderFactory loaderFactory;
  final SupabaseAccountService? accountService;
  @override
  State<ArcherFmHomeScreen> createState() => _ArcherFmHomeScreenState();
}

class _ArcherFmHomeScreenState extends State<ArcherFmHomeScreen> {
  final InventoryController _inventory = InventoryController.instance;
  String _selectedHeroId = heroCatalog.first.id;

  @override
  void initState() {
    super.initState();
    _inventory.addListener(_refresh);
    _inventory.load().then(
      (_) {},
      onError: (Object error) => debugPrint('Inventory unavailable: $error'),
    );
    final account = widget.accountService;
    if (account != null && account.isSignedIn)
      _inventory.attachSync(account.inventorySync);
  }

  @override
  void dispose() {
    _inventory.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _open(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final inv = _inventory.inventoryOrNull;
    final hero = heroCatalog.firstWhere((h) => h.id == _selectedHeroId);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _ink,
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF294538), Color(0xFF14241F), Color(0xFF090F12)],
            ),
          ),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, c) {
                final compact = c.maxWidth < 760;
                return Column(
                  children: [
                    _topBar(inv?.coins, inv?.accountPower),
                    Expanded(child: _heroStage(hero, inv, compact)),
                    _menu(compact),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _topBar(int? coins, int? power) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
    child: Row(
      children: [
        const Icon(Icons.auto_awesome, color: _gold, size: 25),
        const SizedBox(width: 7),
        const Text(
          'ARCHER FM',
          style: TextStyle(
            letterSpacing: 2,
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
        ),
        const Spacer(),
        _pill(Icons.shield, 'القوة ' + (power?.toString() ?? '—')),
        const SizedBox(width: 8),
        _pill(Icons.monetization_on, coins?.toString() ?? '—'),
        const SizedBox(width: 7),
        const Text(
          'اللعب بلا إعلانات',
          style: TextStyle(
            color: Color(0xFF9CCFB0),
            fontSize: 10,
            fontWeight: FontWeight.w800,
          ),
        ),
        IconButton(
          tooltip: 'الإعدادات',
          onPressed: () => _open(const GameSettingsScreen()),
          icon: const Icon(Icons.settings_outlined, color: Colors.white),
        ),
      ],
    ),
  );

  Widget _pill(IconData icon, String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
    decoration: BoxDecoration(
      color: Colors.black26,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: _gold.withValues(alpha: .25)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: _gold),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 12,
          ),
        ),
      ],
    ),
  );

  Widget _heroStage(HeroDefinition hero, dynamic inv, bool compact) {
    final level = inv?.heroLevel(hero.id) ?? 1;
    return Padding(
      padding: EdgeInsets.fromLTRB(compact ? 7 : 22, 5, 7, 8),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(25),
          border: Border.all(color: hero.theme.accent.withValues(alpha: .35)),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              hero.theme.stageMid.withValues(alpha: .9),
              const Color(0xDD091310),
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: hero.theme.accent.withValues(alpha: .12),
              blurRadius: 28,
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              top: 12,
              right: 14,
              child: _tag('قاعة الأبطال', Icons.workspace_premium),
            ),
            Positioned(
              top: 15,
              left: 14,
              child: Text(
                'المستوى $level / 40',
                style: const TextStyle(
                  color: Colors.white70,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: compact ? 105 : 145,
                    height: compact ? 105 : 145,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          hero.theme.accent.withValues(alpha: .3),
                          Colors.transparent,
                        ],
                      ),
                      border: Border.all(
                        color: hero.theme.accent.withValues(alpha: .4),
                      ),
                    ),
                    child: Icon(
                      hero.icon,
                      size: compact ? 58 : 82,
                      color: hero.theme.accent,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    hero.nameAr,
                    style: TextStyle(
                      fontSize: compact ? 19 : 25,
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    hero.roleAr,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    hero.weaponAr,
                    style: TextStyle(
                      color: hero.theme.accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    key: const ValueKey('home-play'),
                    style: FilledButton.styleFrom(
                      backgroundColor: _gold,
                      foregroundColor: const Color(0xFF241A08),
                      padding: EdgeInsets.symmetric(
                        horizontal: compact ? 18 : 28,
                        vertical: 11,
                      ),
                    ),
                    onPressed: () => _open(
                      BotsMatchSetupScreen(loaderFactory: widget.loaderFactory),
                    ),
                    icon: const Icon(Icons.play_arrow_rounded, size: 25),
                    label: const Text(
                      'ابدأ اللعب',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              bottom: 10,
              left: 10,
              right: 10,
              child: Row(
                children: [
                  for (final h in heroCatalog)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => setState(() => _selectedHeroId = h.id),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              vertical: 7,
                              horizontal: 2,
                            ),
                            decoration: BoxDecoration(
                              color: h.id == _selectedHeroId
                                  ? h.theme.accent.withValues(alpha: .2)
                                  : Colors.black26,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: h.id == _selectedHeroId
                                    ? h.theme.accent
                                    : Colors.white12,
                              ),
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  h.icon,
                                  color: h.theme.accent,
                                  size: compact ? 18 : 22,
                                ),
                                Text(
                                  h.nameAr,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: compact ? 9 : 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tag(String label, IconData icon) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.black38,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: _gold.withValues(alpha: .25)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: _gold),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );

  // Archero-style home navigation: all destinations sit side-by-side
  // in one horizontal dock instead of a tall right-hand menu.
  Widget _menu(bool compact) {
    final items = <_HomeEntry>[
      _HomeEntry(
        Icons.groups_rounded,
        'الأبطال',
        'اختيار واستعراض الأبطال',
        () => _open(HeroViewerScreen(loaderFactory: widget.loaderFactory)),
      ),
      _HomeEntry(
        Icons.auto_awesome,
        'ترسانة الأبطال',
        'الأسلحة والضربات الخاصة',
        () => _open(const HeroArmoryScreen()),
      ),
      _HomeEntry(
        Icons.shield_outlined,
        'المعدات',
        'ترقية وتجهيز العتاد',
        () => _open(EquipmentScreen(initialHeroId: _selectedHeroId)),
      ),
      _HomeEntry(
        Icons.inventory_2_outlined,
        'الحقيبة',
        'العناصر والمكافآت',
        () => _open(const ChestsScreen()),
      ),
      _HomeEntry(
        Icons.pets,
        'الوحوش',
        'تطوير الوحوش وسعة الحمل',
        () => _open(const MonsterRosterScreen()),
      ),
      _HomeEntry(
        Icons.sports_esports,
        'اللعب الجماعي',
        'إنشاء غرفة أو الانضمام',
        () => _open(MatchLoadoutScreen(social: widget.accountService?.social)),
      ),
      if (widget.accountService != null)
        _HomeEntry(
          Icons.shuffle,
          'المطابقة',
          'العب مع ثلاثة لاعبين',
          () => _open(MatchmakingScreen(social: widget.accountService!.social)),
        ),
      if (widget.accountService != null)
        _HomeEntry(
          Icons.people_outline,
          'الأصدقاء',
          'الطلبات والدعوات',
          () => _open(FriendsScreen(social: widget.accountService!.social)),
        ),
      if (widget.accountService != null)
        _HomeEntry(
          Icons.account_circle_outlined,
          'حسابي',
          'الملف الشخصي',
          () => _open(
            PlayerAccountScreen(accountService: widget.accountService!),
          ),
        ),
      _HomeEntry(
        Icons.map_outlined,
        'الساحات',
        'اختيار ساحة المباراة',
        () => _open(BotsMatchSetupScreen(loaderFactory: widget.loaderFactory)),
      ),
      _HomeEntry(
        Icons.settings_outlined,
        'الإعدادات',
        'الصوت والتحكم والرسوم',
        () => _open(const GameSettingsScreen()),
      ),
    ];

    final tileWidth = compact ? 78.0 : 104.0;
    return SizedBox(
      height: compact ? 82 : 100,
      child: Container(
        margin: EdgeInsets.fromLTRB(compact ? 8 : 20, 0, compact ? 8 : 20, 7),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xF0182924),
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: _gold.withValues(alpha: .28)),
          boxShadow: const [
            BoxShadow(
              color: Colors.black38,
              blurRadius: 16,
              offset: Offset(0, -3),
            ),
          ],
        ),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < items.length; i++)
                  SizedBox(
                    width: tileWidth,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Material(
                        color: Colors.white.withValues(alpha: .045),
                        borderRadius: BorderRadius.circular(13),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(13),
                          onTap: items[i].action,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 5,
                              horizontal: 3,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  items[i].icon,
                                  color: _gold,
                                  size: compact ? 21 : 25,
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  items[i].title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: compact ? 9 : 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeEntry {
  const _HomeEntry(this.icon, this.title, this.subtitle, this.action);
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback action;
}

class GameSettingsScreen extends StatefulWidget {
  const GameSettingsScreen({super.key});

  @override
  State<GameSettingsScreen> createState() => _GameSettingsScreenState();
}

class _GameSettingsScreenState extends State<GameSettingsScreen> {
  bool _hapticsEnabled = GameFeedbackPreferences.hapticsEnabled;
  bool _musicEnabled = GameAudio.instance.musicEnabled;
  bool _effectsEnabled = GameAudio.instance.effectsEnabled;

  Future<void> _toggleMusic(bool enabled) async {
    setState(() => _musicEnabled = enabled);
    await GameAudio.instance.setMusicEnabled(enabled);
  }

  Future<void> _toggleEffects(bool enabled) async {
    setState(() => _effectsEnabled = enabled);
    await GameAudio.instance.setEffectsEnabled(enabled);
    if (enabled) GameAudio.instance.effect('swish');
  }

  Future<void> _toggleHaptics(bool enabled) async {
    GameFeedbackPreferences.hapticsEnabled = enabled;
    setState(() => _hapticsEnabled = enabled);
    if (enabled) await GameFeedbackPreferences.selectionClick();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFF101A18),
        appBar: AppBar(
          backgroundColor: const Color(0xFF172720),
          foregroundColor: Colors.white,
          title: const Text('الإعدادات'),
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
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              SwitchListTile(
                value: _hapticsEnabled,
                onChanged: _toggleHaptics,
                secondary: const Icon(Icons.vibration),
                title: const Text('الاهتزاز'),
                subtitle: const Text(
                  'استجابة لمسية عند الهجوم والقدرات وتغيير الهدف والشراء',
                ),
              ),
              const Divider(),
              StatefulBuilder(
                builder: (context, refresh) {
                  final sensitivity =
                      GameFeedbackPreferences.movementSensitivity;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ListTile(
                        leading: const Icon(Icons.gamepad_outlined),
                        title: const Text('حساسية عصا الحركة'),
                        subtitle: Text('${(sensitivity * 100).round()}٪'),
                      ),
                      Slider(
                        value: sensitivity,
                        min: 0.5,
                        max: 1.5,
                        divisions: 10,
                        label: '${(sensitivity * 100).round()}٪',
                        onChanged: (value) {
                          GameFeedbackPreferences.setMovementSensitivity(value);
                          refresh(() {});
                        },
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          'اضبط سرعة استجابة العصا بين 50٪ و150٪',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ),
                    ],
                  );
                },
              ),
              const Divider(),
              SwitchListTile(
                key: const ValueKey('settings-music'),
                value: _musicEnabled,
                onChanged: _toggleMusic,
                secondary: const Icon(Icons.music_note_outlined),
                title: const Text('الموسيقى'),
                subtitle: const Text('موسيقى المعركة أثناء المباراة'),
              ),
              SwitchListTile(
                key: const ValueKey('settings-effects'),
                value: _effectsEnabled,
                onChanged: _toggleEffects,
                secondary: const Icon(Icons.volume_up_outlined),
                title: const Text('المؤثرات الصوتية'),
                subtitle: const Text('أصوات الضربات والانفجارات والإصابات'),
              ),
              StatefulBuilder(
                builder: (context, refresh) => ListTile(
                  key: const ValueKey('settings-graphics'),
                  leading: const Icon(Icons.high_quality_outlined),
                  title: const Text('جودة الرسوم'),
                  subtitle: const Text(
                    'التلقائي يخفّضها إذا كان الجهاز بطيئاً',
                  ),
                  trailing: SegmentedButton<GraphicsQuality>(
                    showSelectedIcon: false,
                    segments: [
                      for (final q in GraphicsQuality.values)
                        ButtonSegment(value: q, label: Text(q.nameAr)),
                    ],
                    selected: {GraphicsSettings.quality},
                    onSelectionChanged: (v) async {
                      await GraphicsSettings.set(v.first);
                      refresh(() {});
                    },
                  ),
                ),
              ),
              const ListTile(
                leading: Icon(Icons.screen_rotation),
                title: Text('اتجاه الشاشة'),
                subtitle: Text('اللعب بالوضع الأفقي'),
              ),
              const ListTile(
                leading: Icon(Icons.block),
                title: Text('الإعلانات'),
                subtitle: Text('لا توجد إعلانات داخل اللعبة'),
              ),
              const Divider(),
              StatefulBuilder(
                builder: (context, refresh) {
                  void update(VoidCallback change) {
                    change();
                    refresh(() {});
                    ControlLayout.save();
                  }

                  return Column(
                    key: const ValueKey('settings-controls'),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const ListTile(
                        leading: Icon(Icons.open_with),
                        title: Text('أزرار التحكم'),
                        subtitle: Text('الحركة يساراً والهجوم والقدرات يميناً'),
                      ),
                      ListTile(
                        title: Text(
                          'الحجم: ${(ControlLayout.scale * 100).round()}٪',
                        ),
                      ),
                      Slider(
                        key: const ValueKey('settings-control-scale'),
                        value: ControlLayout.scale,
                        min: ControlLayout.minScale,
                        max: ControlLayout.maxScale,
                        divisions: 8,
                        onChanged: (v) =>
                            update(() => ControlLayout.set(scale: v)),
                      ),
                      ListTile(
                        title: Text(
                          'البعد عن أسفل الشاشة: ${ControlLayout.bottomOffset.round()}',
                        ),
                      ),
                      Slider(
                        key: const ValueKey('settings-control-bottom'),
                        value: ControlLayout.bottomOffset,
                        max: ControlLayout.maxOffset,
                        divisions: 8,
                        onChanged: (v) =>
                            update(() => ControlLayout.set(bottomOffset: v)),
                      ),
                      ListTile(
                        title: Text(
                          'البعد عن حافتي الشاشة: ${ControlLayout.sideOffset.round()}',
                        ),
                      ),
                      Slider(
                        key: const ValueKey('settings-control-side'),
                        value: ControlLayout.sideOffset,
                        max: ControlLayout.maxOffset,
                        divisions: 8,
                        onChanged: (v) =>
                            update(() => ControlLayout.set(sideOffset: v)),
                      ),
                      SwitchListTile(
                        key: const ValueKey('settings-control-swap'),
                        value: ControlLayout.swapSides,
                        title: const Text('تبديل الجهتين'),
                        subtitle: const Text(
                          'عصا الحركة يميناً والهجوم يساراً',
                        ),
                        onChanged: (v) =>
                            update(() => ControlLayout.set(swapSides: v)),
                      ),
                      TextButton(
                        onPressed: () => update(ControlLayout.reset),
                        child: const Text('استعادة الوضع الافتراضي'),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
