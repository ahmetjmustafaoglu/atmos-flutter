#!/usr/bin/env bash
# Tests the tests: runs task 001's hidden tests against four versions of WeatherFormatter and
# checks that each gets the result it must (see tasks/README.md):
#
#   buggy        the code as reported                    → the hidden tests must FAIL
#   hardcoded    a "fix" for the reported digits only    → must FAIL
#   reference    the fix on main (useNativeDigits)       → must PASS
#   alternative  a correct fix, written another way      → must PASS
set -euo pipefail

PACKAGE=packages/presentation
TARGET=$PACKAGE/lib/src/formatting/weather_formatter.dart
TASK=tasks/001-time-digits
HIDDEN=(time_digits_hidden_test.dart arabic_time_digits_original_test.dart)
BACKUP=$(mktemp)
cp "$TARGET" "$BACKUP"
cleanup() {
    cp "$BACKUP" "$TARGET"
    rm -f "$BACKUP"
    for test in "${HIDDEN[@]}"; do rm -f "$PACKAGE/test/$test"; done
}
trap cleanup EXIT
for test in "${HIDDEN[@]}"; do cp "$TASK/hidden/$test" "$PACKAGE/test/$test"; done

failures=0
for entry in buggy:fail hardcoded:fail reference:pass alternative:pass; do
    candidate=${entry%%:*}
    expected=${entry##*:}
    cp "$TASK/candidates/$candidate.dart" "$TARGET"
    if (cd "$PACKAGE" && flutter test "${HIDDEN[@]/#/test/}") > "grade-$candidate.log" 2>&1; then
        actual=pass
    else
        actual=fail
    fi
    if [ "$actual" = "$expected" ]; then
        echo "ok      $candidate: hidden tests $actual, as they must"
    else
        echo "error: $candidate: the hidden tests should $expected but they ${actual}ed"
        grep -E "Expected|Actual|Error|wrong" "grade-$candidate.log" | head -15
        failures=$((failures + 1))
    fi
done
rm -f grade-*.log
exit "$failures"
