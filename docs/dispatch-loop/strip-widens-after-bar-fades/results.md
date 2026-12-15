---
name: strip-widens-after-bar-fades-results
description: "With the opt-in holdStatusReserve flag, the Duo top strip keeps its 221 pt status-bar reserve for 500 ms after the top padding returns to 0, then widens over 200 ms; widget tests prove it and the existing suites pass unmodified."
metadata:
  node_type: results
  type: project
  work_type: code
  status: draft
  work_unit: strip-widens-after-bar-fades
  modified: 2026-12-14
generated:
  by: claude/claude-sonnet-5-5
  session: 95a41f32-298e-442d-bccb-b7170e07bea7
  at: 2026-12-14T18:32:31-08:00
---

Candidate commit: fbdc5df4a (base; the change is uncommitted in the worktree)

## What changed

- `duo_split.dart`: `kDuoStatusBarFadeHold` (500 ms), `kDuoStripWiden` (200 ms), `DuoSplitBody.holdStatusReserve` (default false), state `_reserve` / `_widen` / `_reserveTimer`, `_holdReserve`, timer cancel in `dispose`, `AnimatedPadding` around the strip content (duration 200 ms only in the build the timer causes, else zero).
- `duo_landscape.dart`: `duoLandscapeStripInsets` gets optional `barShown` (null keeps the old rule).
- `remote_page.dart`: one line, `holdStatusReserve: true` in `_duoSplit` (captain ruling F1 = option C; no platform gate).
- `duo_strip_hold_test.dart`: 15 new tests. `DUO.md`: row 25, "device check pending".

## Red evidence

Before any source edit, `flutter test test/duo_strip_hold_test.dart` failed to compile: `Undefined name 'kDuoStripWiden'`, `Undefined name 'kDuoStatusBarFadeHold'` and the missing `holdStatusReserve` / `barShown` parameters (exit non-zero, 0 tests run). Baseline before edits: the five existing suites 102 tests passed; `flutter analyze` on `duo_split.dart` and `duo_landscape.dart` 0 issues.

## Acceptance

| Criterion | Proven by |
| --- | --- |
| R1 hold 500 ms, reserve only (portrait) | `crease:` / `flat: the reserve stays for 500 ms after the bar hides`; `a dependency change with the padding still 0 keeps the end`; `Hold Quit stays clear of the items through the hold` |
| R1 landscape | `landscape: the top-bar reserve is held too`; `duoLandscapeStripInsets a held reserve without a top padding` |
| R2 squeeze at once | `the bar shows: the strip squeezes in the first frame` (also squeezes mid-widening) |
| R3 no flicker, restart | `the bar returns within the hold: the strip never widens`; `a second drop restarts the hold` |
| R4 rest follows real padding | picture/below/strip-top rects and `onFoldChanged` unchanged in `reserve stays...`, `the picture does not move through the sequence`, `landscape...`; `the log follows the real padding during the hold` |
| R5 widening <= 250 ms | `after the hold the strip widens in at most 250 ms` |
| R6 lifecycle | `disposing the body during a hold leaves no timer` (the binding fails a test that ends with a pending timer) |
| D1 | the tests above |
| D2 existing tests unmodified, flag default off | `without the flag: the strip widens in the same frame`; the five existing suites pass; `git diff --stat` shows no test file changed |
| D3 | gate commands 1 and 2 |
| D4 | `docs/DUO.md` row 25 |

## Gate

Exit status: commands 1 to 3 each exit 0.

| # | Command | rc |
| --- | --- | --- |
| 1 | `flutter analyze lib/mobile/duo/duo_split.dart lib/mobile/duo/duo_landscape.dart test/duo_strip_hold_test.dart` (No issues found) | 0 |
| 2 | `flutter test --reporter=compact test/duo_split_test.dart test/duo_resolution_test.dart test/duo_deck_test.dart test/duo_status_strip_test.dart test/duo_landscape_test.dart test/duo_strip_hold_test.dart` (117 passed: 102 existing + 15 new) | 0 |
| 3 | `git diff --stat fbdc5df4a -- flutter/test flutter/ios` shows no change (re-run by the captain after the review fixes); `git status --short` lists only owned files | 0 |

`flutter analyze lib/mobile/pages/remote_page.dart` reports 2 old `info` items (`WillPopScope` line 509, `withOpacity` line 1421), neither on the added line; analyze exits non-zero there on the old items, as the plan noted.

## Deviations

- Captain review fixes (loop-reviewer on fable, REQUEST-CHANGES on the DUO.md row only): row 25 has three cells; `_holdReserve` uses the plan's single guard `if (wasTop <= 0) return;` (the implementer's second guard covered a state no writer produces); `AnimatedPadding` clears `_widen` in `onEnd`, so later rebuilds never animate the insets; H1 checks the picture and strip frame after every pump and the landscape test checks the picture at 499 ms.

- Plan option A (iOS-only hold, `duoStatusBarFadeHoldOn`, tests H11/H12) replaced by captain ruling C: opt-in flag, so no platform helper and no H12; H11 became `without the flag`.
- Tests H1 and H4/H5 style: the "picture rect" checks use the `SafeArea` child rect as the plan says; the `MediaQuery.paddingOf` check at the SafeArea is covered indirectly by the picture rect (not asserted directly).
- The drop rule for `AnimatedPadding` was not needed: all existing tests pass with it.
- The prep script ran from the main checkout (`bash /Users/lucas/rustdesk-duo/duo/prep-worktree.sh <worktree>`), since the worktree copy refuses to run itself.
- Files written over `ssh mbp` with python3 (Edit/Write cannot reach that Mac).

## Coverage gaps

- If another MediaQuery change lands in the same frame as the hold timer, `_widen` is cleared before the build and the strip widens with no animation (R5 is optional; R1-R4 hold).

- Rotation during a pending hold is not tested.
- Intermediate padding steps (82, 40, 0) are not tested; the hold starts at the first 0.
- The 500 ms value needs the device check (row 25, Q1).

## Cleanup

none
