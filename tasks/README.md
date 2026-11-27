# Tasks: turning a real bug into a fair, checkable task (Flutter)

The method used for coding exercises, hiring tests and AI-agent evaluations: take a **real,
hard bug**, describe it as a task, and grade answers with tests that accept **any correct
solution** and reject **hard-coded** ones. The same method exists in the
[React Native](https://github.com/ahmetjmustafaoglu/atmos-react-native/blob/task/dst-midnight-day/tasks/README.md),
[iOS](https://github.com/ahmetjmustafaoglu/atmos-ios/tree/task/dst-missing-day/tasks) and
[Android](https://github.com/ahmetjmustafaoglu/atmos-android/tree/task/arabic-value-order/tasks)
repositories, each with a real bug of its own.

```
tasks/
├── grade.sh                                   ← tests the tests (CI: "Task grader")
└── 001-time-digits/
    ├── ISSUE.md                               ← what the solver gets
    ├── hidden/
    │   ├── time_digits_hidden_test.dart       ← generated times, with their oracle
    │   └── arabic_time_digits_original_test.dart ← the reported case, from main
    └── candidates/
        ├── buggy.dart          ← the code as reported                          → must FAIL
        ├── hardcoded.dart      ← converts only the digits in the screenshot    → must FAIL
        ├── reference.dart      ← the fix now on main (useNativeDigits = false) → must PASS
        └── alternative.dart    ← converts every Arabic-Indic digit afterwards  → must PASS
```

This branch is **the repository as the solver receives it**: `WeatherFormatter` has the
reported code, and the test that would give the answer away lives in `tasks/hidden/`.
`analysis_options.yaml` excludes `tasks/`: those files only compile once `grade.sh` copies them
into the package.

## The bug, and why the tests did not see it
Found in the Arabic screenshots in step 07 (commit `000ad75`): every time on Home showed
`٧:٢٩ ص`. The formatter's own tests passed, because they loaded `intl`'s date data, where `ar`
uses Latin digits. The app never does that: Flutter's Material localizations load **their own**
date data, where `ar` uses Arabic-Indic digits. **A test that sets up the world differently
from the app can pass while the app is wrong.** The hidden tests start the way the app does.

## How the tests stay fair
| Principle | Here |
|---|---|
| **Oracle, not our fix** | the digits are read back out of the text and compared with the wall clock at the place, computed independently; the formatter's internals are never inspected |
| **Generated cases** | 2,000 times across 2026, three languages and twelve UTC offsets (including +5:45 and −9:30), with the seed printed (`--dart-define=TASK_SEED=<n>`) |
| **Two correct methods pass** | `reference.dart` stops `intl` from using native digits; `alternative.dart` converts digits afterwards |
| **Hard-coding fails** | `hardcoded.dart` converts only ٧ ٢ ٩ ٤ ٦, the digits in the screenshot: it passes the reported time and fails 634 of 2,000 others (`١:44 ص`, `6:٥4 م`) |

## Run it
```bash
tasks/grade.sh
# ok      buggy: hidden tests fail, as they must
# ok      hardcoded: hidden tests fail, as they must
# ok      reference: hidden tests pass, as they must
# ok      alternative: hidden tests pass, as they must
```

## In a real evaluation
Keep `hidden/` and `candidates/` outside the repository the solver works in, give them
`ISSUE.md` and this branch, and grade with the hidden tests plus the project's own checks.
