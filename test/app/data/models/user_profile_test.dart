import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/data/models/user_profile.dart';

void main() {
  group('nameIssue', () {
    test('accepts an empty name and one within the limit', () {
      expect(nameIssue(''), isNull);
      expect(nameIssue('Anshu Tripathy'), isNull);
      expect(nameIssue('a' * profileNameMaxLength), isNull);
    });

    test('rejects a name one character over the limit', () {
      expect(
        nameIssue('a' * (profileNameMaxLength + 1)),
        ProfileFieldIssue.nameTooLong,
      );
    });

    test('rejects control characters', () {
      expect(
        nameIssue('Anshu\u0000Tripathy'),
        ProfileFieldIssue.nameControlCharacters,
      );
      expect(
        nameIssue('Anshu\nTripathy'),
        ProfileFieldIssue.nameControlCharacters,
      );
      expect(
        nameIssue('Anshu\u007FTripathy'),
        ProfileFieldIssue.nameControlCharacters,
      );
    });
  });

  group('birthDateIssue', () {
    test('accepts an empty field and a real past date', () {
      expect(birthDateIssue(''), isNull);
      expect(birthDateIssue('1991-06-14'), isNull);
    });

    test('reports a malformed or impossible date', () {
      expect(birthDateIssue('14/06/1991'), ProfileFieldIssue.birthDateFormat);
      expect(birthDateIssue('1991-13-40'), ProfileFieldIssue.birthDateFormat);
      expect(birthDateIssue('1991-02-29'), ProfileFieldIssue.birthDateFormat);
    });

    test('requires a date after 1900-01-01', () {
      expect(
        birthDateIssue('1900-01-01'),
        ProfileFieldIssue.birthDateBefore1900,
      );
      expect(
        birthDateIssue('1899-06-14'),
        ProfileFieldIssue.birthDateBefore1900,
      );
    });

    test('rejects a future date', () {
      final tomorrow = dayKeyFor(istToday().add(const Duration(days: 1)));
      expect(birthDateIssue(tomorrow), ProfileFieldIssue.birthDateFuture);
    });
  });

  group('heightIssue', () {
    test('accepts an empty field and the inclusive range', () {
      expect(heightIssue(''), isNull);
      expect(heightIssue('50'), isNull);
      expect(heightIssue('178'), isNull);
      expect(heightIssue('250'), isNull);
    });

    test('rejects values outside 50 to 250 cm', () {
      expect(heightIssue('49.9'), ProfileFieldIssue.heightRange);
      expect(heightIssue('251'), ProfileFieldIssue.heightRange);
    });

    test('rejects text and non-finite numbers', () {
      expect(heightIssue('tall'), ProfileFieldIssue.heightRange);
      expect(heightIssue('NaN'), ProfileFieldIssue.heightRange);
      expect(heightIssue('Infinity'), ProfileFieldIssue.heightRange);
    });
  });

  group('weightIssue', () {
    test('accepts an empty field and the inclusive range', () {
      expect(weightIssue(''), isNull);
      expect(weightIssue('20'), isNull);
      expect(weightIssue('72'), isNull);
      expect(weightIssue('300'), isNull);
    });

    test('rejects values outside 20 to 300 kg', () {
      expect(weightIssue('19.9'), ProfileFieldIssue.weightRange);
      expect(weightIssue('300.1'), ProfileFieldIssue.weightRange);
    });

    test('rejects text and non-finite numbers', () {
      expect(weightIssue('heavy'), ProfileFieldIssue.weightRange);
      expect(weightIssue('NaN'), ProfileFieldIssue.weightRange);
      expect(weightIssue('Infinity'), ProfileFieldIssue.weightRange);
    });
  });

  group('birthDateError', () {
    test('maps each issue to a message the old screen can show', () {
      expect(birthDateError(''), isNull);
      expect(birthDateError('1991-06-14'), isNull);
      expect(birthDateError('14/06/1991'), contains('YYYY-MM-DD'));
      expect(birthDateError('1900-01-01'), contains('1900'));
      final tomorrow = dayKeyFor(istToday().add(const Duration(days: 1)));
      expect(birthDateError(tomorrow), contains('future'));
    });
  });
}
