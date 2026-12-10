import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Bumped when server-side health data or the API configuration changes.
/// Every provider that reads health data from the API watches it, so one bump
/// reloads all of them.
final healthDataRevisionProvider = StateProvider<int>((ref) => 0);
