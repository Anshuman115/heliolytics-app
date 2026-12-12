import 'dart:async';
import 'dart:convert';

import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/feedback.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/app/app_version_service.dart';
import 'package:heliolytics/app/data/services/app/feedback_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/storage/feedback_pending_storage.dart';
import 'package:heliolytics/app/modules/help/controllers/help_controller.dart';

class MockFeedbackService extends Mock implements FeedbackService {}

/// Log lines a test hands the controller, one per entry.
class FakeLogLines {
  List<String> lines = const [];

  Future<List<String>> readAllLines() async => lines;
}

/// An in-memory key store, so a test sees exactly what the pending note
/// storage kept.
class RecordingKeyStore implements AuthKeyStore {
  final values = <String, String>{};

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> delete(String key) async => values.remove(key);

  /// The stored note as JSON, for order checks against the send.
  Map<String, dynamic>? pendingJson() {
    final raw = values[FeedbackPendingStorage.storageKey];
    if (raw == null) return null;
    return Map<String, dynamic>.from(jsonDecode(raw) as Map);
  }
}

/// A controller over the mocks with the version the About row would show.
HelpController helpController({
  required MockFeedbackService feedback,
  required FeedbackPendingStorage pending,
  required ConnectivityState connectivity,
  required FakeLogLines logStore,
  String version = '1.9.0',
  DateTime Function()? now,
}) {
  final appVersion = AppVersionService()..version.value = version;
  return HelpController(
    feedback: feedback,
    pending: pending,
    connectivity: connectivity,
    version: appVersion,
    readLogLines: logStore.readAllLines,
    now: now ?? () => DateTime.utc(2026, 12, 5, 9, 30),
  );
}

/// The note the form builds when kind is bug and the text names the strip.
FeedbackNote formNote({String? log}) => FeedbackNote(
  kind: FeedbackKind.bug,
  text: 'Sleep strip is hard to read at night.',
  appVersion: '1.9.0',
  log: log,
);

/// The successful server answer.
FeedbackReply receivedReply({String id = 'fb_01'}) =>
    FeedbackReply(id: id, received: receivedValue);

const bool receivedValue = true;
