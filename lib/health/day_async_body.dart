import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/app/data/services/health/health_data_refresh_coordinator.dart';
import 'package:heliolytics/ui/components/helio_loading.dart';
import 'package:heliolytics/ui/error_view.dart';

class DayAsyncBody<T> extends ConsumerWidget {
  const DayAsyncBody({
    super.key,
    required this.dayKey,
    required this.value,
    required this.data,
    this.scrollable = true,
  });

  const DayAsyncBody.status({
    super.key,
    required this.dayKey,
    required this.value,
    this.scrollable = false,
  }) : data = null;

  final String dayKey;
  final AsyncValue<T> value;
  final Widget Function(T)? data;
  final bool scrollable;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> refresh() =>
        ref.read(healthDataRefreshCoordinatorProvider).refreshDay(dayKey);

    Widget state(Widget child) => scrollable
        ? ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [const SizedBox(height: 160), child],
          )
        : child;

    final body = value.when(
      loading: () => state(const HelioLoading()),
      error: (error, _) => state(ErrorView(error: error, onRetry: refresh)),
      data: (value) => data?.call(value) ?? const SizedBox.shrink(),
    );
    return scrollable
        ? RefreshIndicator(onRefresh: refresh, child: body)
        : body;
  }
}
