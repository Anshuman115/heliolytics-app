/// Words the manual sync prompt shows.
abstract final class ManualSyncPromptCopy {
  /// Title of the note that explains why a manual sync did not start.
  static const String noteTitle = 'Sync';

  /// The button's label while the sync runs.
  static const String syncing = 'Syncing';

  /// Shown when a run stops without saying why.
  static const String failed = 'Sync failed. Try again.';
}
