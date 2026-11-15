import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'package:heliolytics/app/app_router.dart';
import 'package:heliolytics/ui/components/helio_backdrop.dart';
import 'package:heliolytics/ui/theme/helio_theme.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/core/secure_store/auth_key_store.dart';
import 'package:heliolytics/core/secure_store/secure_key_store.dart';
import 'package:heliolytics/health/data/cache_box_bootstrap.dart';
import 'package:heliolytics/api/config/api_config_storage.dart';
import 'package:heliolytics/core/build_config.dart';
import 'package:heliolytics/core/logging/app_logger.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: HelioColors.systemNavigationBar,
    ),
  );
  await Hive.initFlutter();
  await ensureDailyBundleCacheBox(
    log: (message) => AppLogger.instance.log(message, tag: 'cache'),
  );

  final container = ProviderContainer(
    overrides: [authKeyStoreProvider.overrideWithValue(SecureKeyStore())],
  );

  await container.read(apiConfigStorageProvider).ensureDevDefaults();

  final auth = container.read(authKeyStorageProvider);
  if (defaultStrapAuthKey.isNotEmpty && !await auth.hasKey()) {
    await auth.save(defaultStrapAuthKey);
  }
  if (defaultStrapMac.isNotEmpty && !await auth.hasMac()) {
    await auth.saveMac(defaultStrapMac);
  }

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const HeliolyticsApp(),
    ),
  );
}

class HeliolyticsApp extends ConsumerWidget {
  const HeliolyticsApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Heliolytics',
      debugShowCheckedModeBanner: false,
      theme: buildHelioTheme(),
      themeMode: ThemeMode.dark,
      routerConfig: ref.watch(appRouterProvider),
      // One ambient gradient behind every route; scaffolds are
      // transparent so it shows through consistently.
      builder: (context, child) =>
          HelioBackdrop(child: child ?? const SizedBox.shrink()),
    );
  }
}
