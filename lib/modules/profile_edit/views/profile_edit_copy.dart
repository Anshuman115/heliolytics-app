import 'package:heliolytics/data/models/user_profile.dart';

/// The words the Profile edit screen puts around its form.
abstract final class ProfileEditCopy {
  static const String title = 'Profile';
  static const String caption = 'PROFILE';
  static const String heroTitle = 'About you';
  static const String note = 'all optional';

  static const String nameLabel = 'NAME';
  static const String birthDateLabel = 'BIRTH DATE';
  static const String sexLabel = 'SEX FOR LOAD';
  static const String heightLabel = 'HEIGHT';
  static const String weightLabel = 'WEIGHT';

  static const String centimetres = 'cm';
  static const String kilograms = 'kg';

  static const String nameHint = 'Your name';
  static const String birthDateHint = 'YYYY-MM-DD';
  static const String emptyValue = '\u2014';

  static const String extras = 'Profile extras';
  static const String save = 'Save';
  static const String saving = 'Saving\u2026';
  static const String savedToast = 'Profile saved';
  static const String savedOnDevice = 'Saved on device';
  static const String cloudSaveFailed = 'Cloud save failed';
  static const String retry = 'Retry';
  static const String notSaved = 'Not saved';
  static const String phoneSaveFailed = 'This phone could not store it';

  static const String offlineTitle = "You're offline";
  static const String offlineSub = 'Showing saved copy';
  static const String noProfile = 'No profile';
  static const String loadFailed = "Profile didn't load.";
  static const String tryAgain = 'Try again';

  static const String nameTooLong = 'Keep under 100 characters.';
  static const String controlCharacters = 'Remove control characters.';
  static const String birthDateFormat = 'Use YYYY-MM-DD.';
  static const String birthDateBefore1900 = 'Must be after 1900-01-01.';
  static const String birthDateFuture = 'Cannot be in the future.';
  static const String heightRange = 'Range 50\u2013250 cm.';
  static const String weightRange = 'Range 20\u2013300 kg.';

  /// The line drawn under a field, or null when the field is fine.
  static String? errorFor(ProfileFieldIssue? issue) => switch (issue) {
    null => null,
    ProfileFieldIssue.nameTooLong => nameTooLong,
    ProfileFieldIssue.nameControlCharacters => controlCharacters,
    ProfileFieldIssue.birthDateFormat => birthDateFormat,
    ProfileFieldIssue.birthDateBefore1900 => birthDateBefore1900,
    ProfileFieldIssue.birthDateFuture => birthDateFuture,
    ProfileFieldIssue.heightRange => heightRange,
    ProfileFieldIssue.weightRange => weightRange,
  };
}
