import 'dart:math';

import 'package:atmos_presentation/atmos_presentation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Hidden tests for task 001 (see ../ISSUE.md): times show Latin digits and the right time, in
/// every language, **with the date data the app really loads**. That last part is the trap the
/// original bug hid behind: tests that loaded intl's own data first saw Latin digits anyway.
///
/// The oracle does not look at how the formatter works. It reads the digits back out of the
/// text and compares them with the wall clock at the place, computed independently.
void main() {
  setUpAll(() async {
    // What the app does at start-up: Material's localizations load their own date data.
    for (final language in ['en', 'tr', 'ar']) {
      await GlobalMaterialLocalizations.delegate.load(Locale(language));
    }
  });

  /// Any decimal digit that is not 0–9 (Arabic-Indic, Eastern Arabic-Indic, …).
  final otherDigits = RegExp(r'(?![0-9])\p{Nd}', unicode: true);
  final marks = RegExp('[‎‏؜⁦-⁩]');

  test('the reported time: sunrise in Istanbul reads 7:46 with Latin digits', () {
    final format = WeatherFormatter('ar', utcOffset: const Duration(hours: 3));
    final text = format.time(DateTime.utc(2026, 11, 11, 4, 46)).replaceAll(marks, '');
    expect(text, isNot(contains(otherDigits)), reason: text);
    expect(text, contains('7:46'));
  });

  test('every time, in every language and offset, has Latin digits and the right time', () {
    final seed =
        int.tryParse(const String.fromEnvironment('TASK_SEED')) ??
        DateTime.now().microsecondsSinceEpoch % 1000000;
    final random = Random(seed);
    const offsets = [-12, -9.5, -5, -3, 0, 1, 3, 3.5, 5.75, 9, 12.75, 14];
    final problems = <String>[];
    for (var i = 0; i < 2000; i++) {
      final language = ['en', 'tr', 'ar'][random.nextInt(3)];
      final hours = offsets[random.nextInt(offsets.length)];
      final offset = Duration(minutes: (hours * 60).round());
      final instant = DateTime.utc(2026, 1, 1).add(Duration(minutes: random.nextInt(525600)));
      final text = WeatherFormatter(
        language,
        utcOffset: offset,
      ).time(instant).replaceAll(marks, '');
      final wall = instant.add(offset);
      final numbers = RegExp('[0-9]+').allMatches(text).map((m) => int.parse(m[0]!)).toList();
      final hour12 = wall.hour % 12 == 0 ? 12 : wall.hour % 12;
      final ok =
          !text.contains(otherDigits) &&
          numbers.length == 2 &&
          numbers[1] == wall.minute &&
          (numbers[0] == wall.hour || numbers[0] == hour12);
      if (!ok) problems.add('$language ${wall.toIso8601String()} → "$text"');
    }
    expect(
      problems,
      isEmpty,
      reason:
          'Replay with --dart-define=TASK_SEED=$seed. '
          '${problems.length} wrong, for example ${problems.take(5)}',
    );
  });

  test('day names stay words, and other values keep Latin digits', () {
    final format = WeatherFormatter('ar', utcOffset: const Duration(hours: 3));
    final day = format.dayName(DateTime.utc(2026, 11, 11, 12));
    expect(day, isNot(contains(otherDigits)));
    expect(day, isNotEmpty);
    expect(format.percentage(69).replaceAll(marks, ''), '69%');
  });
}
