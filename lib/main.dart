import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'package:heliolytics/app/app_router.dart';
import 'package:heliolytics/ui/components/helio_backdrop.dart';
import 'package:heliolytics/ui/theme/helio_theme.dart';
import 'package:heliolytics/app/bluetooth_prompt_provider.dart';
import 'package:heliolytics/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/core/secure_store/secure_key_store.dart';
import 'package:heliolytics/health/data/cache_box_bootstrap.dart';
import 'package:heliolytics/api/config/api_config_storage.dart';
import 'package:heliolytics/core/constants.dart';
import 'package:heliolytics/core/logging/app_logger.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Color(0xFF070A10),
    ),
  );
  await Hive.initFlutter();
  await ensureDailyBundleCacheBox(
    log: (message) => AppLogger.instance.log(message, tag: 'cache'),
  );

  final store = SecureKeyStore();

  // Seeds an optional build-time API origin.
  await ApiConfigStorage(store).ensureDevDefaults();

  // Seed strap auth key and MAC from dart-define if provided
  if (defaultStrapAuthKey.isNotEmpty) {
    final existing = await store.read(authKeyStorageKey);
    if (existing == null || existing.isEmpty) {
      await store.write(authKeyStorageKey, defaultStrapAuthKey);
    }
  }
  if (defaultStrapMac.isNotEmpty) {
    final existing = await store.read(strapMacStorageKey);
    if (existing == null || existing.isEmpty) {
      await store.write(strapMacStorageKey, defaultStrapMac);
    }
  }

  runApp(
    ProviderScope(
      overrides: [authKeyStoreProvider.overrideWithValue(store)],
      child: const HeliolyticsApp(),
    ),
  );
}

class HeliolyticsApp extends ConsumerWidget {
  const HeliolyticsApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    ref.listen<bool>(bluetoothPromptProvider, (prev, next) {
      if (next != true) return;
      final ctx = router.routerDelegate.navigatorKey.currentContext;
      ref.read(bluetoothPromptProvider.notifier).state = false;
      if (ctx == null) return;
      showDialog(
        context: ctx,
        builder: (_) => AlertDialog(
          title: const Text('Bluetooth is off'),
          content: const Text('Turn on Bluetooth to sync with your strap.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    });
    return MaterialApp.router(
      title: 'Heliolytics',
      debugShowCheckedModeBanner: false,
      theme: buildHelioTheme(),
      themeMode: ThemeMode.dark,
      routerConfig: router,
      // One ambient gradient behind every route; scaffolds are
      // transparent so it shows through consistently.
      builder: (context, child) =>
          HelioBackdrop(child: child ?? const SizedBox.shrink()),
    );
  }
}
