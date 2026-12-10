import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';

final authKeyStatusProvider = FutureProvider<bool>(
  (ref) => ref.watch(authKeyStorageProvider).hasKey(),
);
