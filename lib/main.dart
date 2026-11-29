import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'game/audio/game_audio.dart';
import 'game/controls/control_layout.dart';
import 'game/settings/graphics_quality.dart';
import 'game/auth/account_gate.dart';
import 'game/auth/supabase_account_service.dart';
import 'hero/hero_assets.dart';
import 'hero/hero_catalog.dart';
import 'home/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GameAudio.instance = GameAudio();

  // Render the first frame before waiting on preferences, orientation or
  // optional account setup. These platform calls can be very slow on a
  // first Android launch (especially software-rendered devices).
  runApp(const _ArcherFmBootstrap());

  unawaited(
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]).catchError((Object error) {
      debugPrint('Landscape orientation request failed: $error');
    }),
  );
}

class _ArcherFmBootstrap extends StatefulWidget {
  const _ArcherFmBootstrap();

  @override
  State<_ArcherFmBootstrap> createState() => _ArcherFmBootstrapState();
}

class _ArcherFmBootstrapState extends State<_ArcherFmBootstrap> {
  SupabaseAccountService? _accountService;

  @override
  void initState() {
    super.initState();
    unawaited(_loadOptionalStartupServices());
  }

  Future<void> _loadOptionalStartupServices() async {
    // All settings are optional: defaults are valid until stored values arrive.
    try {
      await Future.wait([
        GameAudio.instance.loadPreferences(),
        ControlLayout.load(),
        GraphicsSettings.load(),
      ]).timeout(const Duration(seconds: 5));
    } catch (error) {
      debugPrint('Startup preferences deferred: $error');
    }

    try {
      final service = await SupabaseAccountService
          .initializeFromEnvironment()
          .timeout(const Duration(seconds: 5));
      if (!mounted) return;
      setState(() => _accountService = service);
    } catch (error) {
      // The offline game remains available if account setup is slow or absent.
      debugPrint('Optional account service unavailable at startup: $error');
    }
  }

  @override
  Widget build(BuildContext context) =>
      ArcherFmApp(accountService: _accountService);
}

class ArcherFmApp extends StatelessWidget {
  const ArcherFmApp({super.key, this.loaderFactory, this.accountService});

  /// Tests inject fake loaders; the running game decodes the bundled atlases.
  final HeroLoaderFactory? loaderFactory;
  final SupabaseAccountService? accountService;

  @override
  Widget build(BuildContext context) {
    final hero = heroCatalog.first;
    return MaterialApp(
      title: 'Archer FM',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: hero.theme.accent,
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: hero.theme.stageBottom,
        useMaterial3: true,
      ),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: accountService == null
            ? ArcherFmHomeScreen(
                loaderFactory: loaderFactory ?? defaultHeroLoaderFactory,
              )
            : AccountGate(
                accountService: accountService!,
                child: ArcherFmHomeScreen(
                  loaderFactory: loaderFactory ?? defaultHeroLoaderFactory,
                  accountService: accountService,
                ),
              ),
      ),
    );
  }
}
