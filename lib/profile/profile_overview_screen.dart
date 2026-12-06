import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:heliolytics/viaduct/routes/app_routes.dart';
import 'package:heliolytics/ui/components/helio_top_bar.dart';
import 'package:heliolytics/ui/components/helio_orb_bar.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/health/data/day_bundle_provider.dart';
import 'package:heliolytics/profile/onboarding_provider.dart';
import 'package:heliolytics/health/data/selected_day_provider.dart';
import 'package:heliolytics/profile/profile_overview_content.dart';
import 'package:heliolytics/health/monitor/profile_history_section.dart';
import 'package:heliolytics/health/day_async_body.dart';

class ProfileOverviewScreen extends ConsumerWidget {
  const ProfileOverviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(onboardingProvider).profile;
    final dayKey = ref.watch(todayDayKeyProvider);
    final bundle = ref.watch(dayBundleProvider(dayKey));
    return Scaffold(
      appBar: HelioTopBar(
        showBack: true,
        title: 'Profile',
        actions: [
          IconButton(
            tooltip: 'Edit profile',
            icon: const Icon(Icons.edit_outlined, size: 24),
            onPressed: () => Get.toNamed(Routes.profile),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          HelioSpacing.lg,
          HelioSpacing.lg,
          HelioSpacing.lg,
          HelioSpacing.shellContentBottomPadding,
        ),
        children: [
          ProfileIdentity(profile: profile),
          const SizedBox(height: HelioSpacing.lg),
          DayAsyncBody(
            dayKey: dayKey,
            value: bundle,
            scrollable: false,
            data: (data) => ProfileTodaySummary(day: data.day),
          ),
          const SizedBox(height: HelioSpacing.xl),
          const ProfileHistorySection(),
          const SizedBox(height: HelioSpacing.xl),
          ProfileDataSection(profile: profile),
        ],
      ),
      bottomNavigationBar: const HelioOrbBar(),
    );
  }
}
