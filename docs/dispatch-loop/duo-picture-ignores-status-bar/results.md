---
name: duo-picture-ignores-status-bar-results
description: "On the Duo inner screen the picture's top and bottom no longer move with the iOS status bar's padding, and the squeezed strip ends at 448 pt with the eight shortcut buttons 14 pt from each end; widget tests prove it."
metadata:
  node_type: results
  type: project
  work_type: code
  status: stable
  work_unit: duo-picture-ignores-status-bar
  modified: 2026-12-03
generated:
  by: claude/claude-sonnet-5-5
  session: 36bc1b01-f874-4ba4-ad49-cf63f853ac03
  at: 2026-12-03T04:36:00-08:00
---

# Results: the picture ignores the status bar

Candidate commit: 4ccbef59a

Ran as claude-sonnet-5-5. Files changed (uncommitted, on base 5705f9d07): `flutter/lib/mobile/duo/duo_split.dart` (E1-E4), `flutter/lib/mobile/duo/duo_status_strip.dart` (side padding), `flutter/test/duo_split_test.dart` (T1, T2).

## Acceptance → tests

| Done-when | Proven by |
| --- | --- |
| D1. Picture rect equals `fromLTRB(0, pictureTop, 669, pictureBottom)` at padding 0, 60, 82, 0 in four layouts; `onFoldChanged` 0 | `pictureStays` x4 in `duo_split_test.dart`: `crease 16:9`, `crease 4:3`, `flat`, `held crease` (`a status bar does not move the picture`); `staysUnderTheStatusBar` child top `stripHeight - 60` |
| D2. `duoCanvasHeight` 376.31 at padding 82 and 100; fallbacks keep their values | `duoCanvasHeight caps the height above the split only` (82 line, 100 line, 399.5 at 500, cover 0) |
| D2. A tap in the reserved width stops at the strip | `a tap in the width kept for the status bar stops at the strip` |
| D2a. Bar shown: eight slots of 52.5 pt, Mission left = 448 - Hold Quit right, right end at most 434; bar hidden: 72 pt slots from 46.5 to 622.5 | `bar shown: Hold Quit is as far from the items as Mission is from the left edge`; `the squeezed strip keeps its eight buttons` (448 pt box, 14 to 434) |
| R4/R6. Strip rect 0 to 448 with the bar, full width without | `a top padding of 60`, `staysUnderTheStatusBar` x3, `held crease` strip rects |
| D3. Duo tests and analyze pass | Gate table |

## Gate

| Command | Exit status | Result |
| --- | --- | --- |
| `flutter analyze lib/mobile/duo test/duo_split_test.dart`, before edits | exit 0 | No issues found |
| same, after edits | exit 0 | No issues found (no new issue) |
| Gate 1: `flutter test test/duo_split_test.dart test/duo_resolution_test.dart test/duo_deck_test.dart test/duo_status_strip_test.dart` | exit 0 | 70 passed, 0 failed |
| Gate 3: red check (both source files set to HEAD, `flutter test test/duo_split_test.dart`) | exit 1 (expected) | 13 failed, 18 passed, no compile error; restored, `git diff --stat` shows the edits, gate 1 again exit 0 (70 passed) |
| Gate 4: `flutter test test/duo_*_test.dart` | exit 0 | 91 passed, 0 failed |

## Red check output

Old `duo_split.dart` and `duo_status_strip.dart` at HEAD, new test file (failing test names and assertion lines):

```
the strip always shows a top padding of 60: the strip stays at the top [E]            (width: Expected 448, Actual 509.0)
the strip always shows crease 16:9 / 4:3 / flat: a status bar does not move the strip or the fit area [E]
    Expected: Rect:<Rect.fromLTRB(0.0, 0.0, 448.0, 79.2)>  Actual: Rect:<Rect.fromLTRB(0.0, 0.0, 509.0, 79.2)>
    (4:3: 448.0, 56.0 vs 509.0, 56.0; flat: 448.0, 60.0 vs 509.0, 60.0)
the strip always shows crease 16:9 / 4:3 / flat / held crease: a status bar does not move the picture [E]
    Expected: a numeric value within <0.001> of <56.0>  Actual: <60.0>   (4:3, pad 60)
    Expected: Rect:<Rect.fromLTRB(0.0, 0.0, 448.0, ...)>  Actual: Rect:<Rect.fromLTRB(0.0, 0.0, 509.0, ...)>   (other layouts, pad 60)
the strip always shows a tap in the width kept for the status bar stops at the strip [E]   (Expected 448, Actual 509.0)
the strip always shows bar shown: Hold Quit is as far from the items as Mission is from the left edge [E]   (Expected 448, Actual 509.0)
the strip always shows the squeezed strip keeps its eight buttons [E]   (no widget with key 'duo-shortcut-copy': 5 buttons)
the strip always shows held crease: a status bar does not move the strip or the picture [E]
duoCanvasHeight caps the height above the split only [E]   (Expected within 0.01 of 376.31, Actual 355.5)
Some tests failed.
```

## Deviations

- T2 `pictureStays`: the plan's `MediaQuery.paddingOf(tester.element(picture)).top` returned 0 because the `SafeArea` removes the padding for its descendants. The check now reads the `SafeArea` element (`find.byType(SafeArea)`). The assertion is not weakened.
- Red check: tests with several expects stop at the first failing one. At padding 60 the strip-width check (509, not 448) fails before the picture-top check at 82 can run in the 16:9, flat and held cases; only the 4:3 case reaches the top check (60, not 56). Each old-code failure is still a test failure and none a compile error.
- `dart format` reflowed lines the plan does not change (`duo_split.dart` the child height, `duo_status_strip.dart` the `name:` line, `duo_split_test.dart` four hunks); I reverted all of them by hand. The final diff holds only planned changes.
- Environment: none; the generated bridge files were already in the worktree.

Cleanup: none (scratch copies only in `/tmp` on the MBP)

## Captain verification (claude-opus-5-5)

| Command | Exit status | Result |
| --- | --- | --- |
| `flutter test test/duo_*_test.dart --reporter=compact` | exit 0 | 91 passed |
| `flutter analyze lib/mobile/duo test/duo_split_test.dart`, after both red checks were restored | exit 0 | No issues found |
| Targeted red check 1: only `duoPictureOffset` (old clamp) and `duoCanvasHeight` (old `max(pictureTop, paddingTop)`) reverted, new strip kept; `flutter test test/duo_split_test.dart` | exit 1 (expected) | 6 failures: the four `a status bar does not move the picture` cases (16:9 top 82.0 for 79.1875, the device bug; 4:3 top 60.0 for 56), crease 4:3 offset 0.0 for -4.0, `duoCanvasHeight caps…`; file restored (`cmp` equal) |
| Targeted red check 2: only the strip block reverted to `799a561db` form (no backing, new reserve) | exit 1 (expected) | 1 failure: `a tap in the width kept for the status bar stops at the strip` (taps expected 0, actual 1); file restored (`cmp` equal) |

So each fix part has a test that fails without it: picture top (red check 1), backing (red check 2),
squeeze geometry (the producer's red check: 509 for 448 and 5 buttons).

## Review dispositions (loop-reviewer, claude-fable-5-2: APPROVE-WITH-NITS)

| # | Finding | Disposition |
| --- | --- | --- |
| 1 | results cite captain rulings that the plan does not hold | fixed: `plan.md` gains a "Captain rulings" section |
| 2 | no red run for the backing, nor for the 82 pt picture top in all cases | fixed: targeted red checks 1 and 2 above |
| 3 | analyze after the red-check restore not shown | fixed: row above (exit 0, no issues) |
| 4 | candidate commit and status placeholders | fixed at commit time |
| 5 | the 221 pt reserve is fixed for any width | no change: strip layouts exist only on the 669 pt inner portrait view; recorded as a known limitation |

## Known limitations

- `_updateRect` in `remote_page.dart` has no unit test (captain ruling 4 in `plan.md`); the device check covers it.
- The 448 pt start of the status-bar items is a worst case from one screenshot; iOS gives no frames, so more items can cover Hold Quit again.
- The black strip backing shows in every strip layout, also without `above` (captain ruling 1 in `plan.md`).
- The 221 pt reserve is derived from the 669 pt inner view and does not scale with the width; only that view has strip layouts.
- With fewer status-bar items than the worst case (no cellular icon, no Focus, no live activity), the gap at the right of Hold Quit is larger than Mission's gap by the free space; iOS gives no item frames, so the gap is equal only in the worst case.
