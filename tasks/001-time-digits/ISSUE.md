# Task 001 — Arabic times show Arabic-Indic digits

> This is the task **as a solver receives it**: the symptom, how to see it, what "done" means.
> It does not say where the bug is or how to fix it.

## Reported
> "With the phone in Arabic, the hourly list and sunrise say **٧:٢٩ ص**, but temperatures say
> **15°**. The app is supposed to use Latin digits everywhere." (from the Arabic screenshot)

## Reproduce
Run the app in Arabic, or in a test, do what the app does at start-up (Material's
localizations load their own date data) and then format a time with `WeatherFormatter('ar')`.

## Background you need
The product decision (ADR-0005) is that Arabic uses **Latin digits** (0–9) everywhere, as
the Android, iOS and React Native apps do. Dates and numbers are formatted with `intl`. Which
digits `intl` uses depends on the locale data that was loaded, and more than one part of the
app loads locale data.

## Acceptance criteria (the specification the hidden tests check)
1. Every time `WeatherFormatter` shows, in English, Turkish and Arabic, and for any place's UTC
   offset, uses only the digits 0–9.
2. The time shown is the right wall-clock time at the place (hours and minutes).
3. This holds **with the date data the app really loads at start-up**, whatever loaded it.
4. Day names stay words; the other values (temperatures, percentages, wind) keep Latin digits.

## Constraints
- No new dependency. Keep `WeatherFormatter`'s API.

## Done when
- The hidden tests pass. They check thousands of generated times, not only the reported one.
- The existing checks pass: format, analyze, source rules and `tool/test_all.sh`.
