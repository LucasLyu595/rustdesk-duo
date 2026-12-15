---
name: landscape-shows-top-strip-results
description: "On the unfolded Duo in landscape the top status strip shows above the picture when the fitted picture leaves 56 pt above it, the picture keeps its rect, the strip hides under the soft keyboard, and the bottom bar is 48 pt in total; widget tests prove it."
metadata:
  node_type: results
  type: project
  work_type: code
  status: draft
  work_unit: landscape-shows-top-strip
  modified: 2026-12-14
generated:
  by: claude/claude-sonnet-5-5
  session: 95a41f32-298e-442d-bccb-b7170e07bea7 (captain; implementer agent ab54f89ff9a3fec41)
  at: 2026-12-14T18:05:15-08:00
---

# Results: landscape shows the top strip

Candidate commit: 92a4f4d8d (change left uncommitted on base ba404fedb)

Ran as claude-sonnet-5-5. Files changed (uncommitted): flutter/lib/mobile/duo/duo_landscape.dart (new, E1), flutter/lib/mobile/duo/duo_fold.dart (E2), flutter/lib/mobile/duo/duo_split.dart (E3), flutter/lib/models/model.dart (E4), flutter/lib/mobile/pages/remote_page.dart (E5), docs/DUO.md (E6, row 24), flutter/test/duo_landscape_test.dart (new, 26 tests). project.pbxproj untouched; no existing test edited.

## Acceptance

| Criterion | Proven by |
| --- | --- |
| R1/D1 strip rect 0,0 to 951x56; picture below 56 with the same size and place; canvas 557 | `16:9 fits: the picture area is 56 to 613`, `16:9: the strip is at the top and the picture keeps its rect` (gate command 2) |
| R2 no tap reaches the picture through the strip | `a tap on the strip does not reach the picture` |
| R1/D2 4:3: no strip, layout as before | `4:3 does not fit`, `4:3: no strip, the child fills the body` |
| R3/D3 top padding 20: strip top 0, right end 730; right inset 85: strip ends 866; left inset kept | `a top padding of 20...`, `a right inset of 85...`, `strip insets...` |
| R3 real strip keeps eight buttons at 866 and 730 pt | `the real strip keeps eight buttons with right inset 85 / top padding 20` |
| D5 boundary aspect fits, just above does not | `the boundary aspect fits and a taller picture does not` |
| R4/D1 bar 48 pt with no bottom inset, buttons >= 40, icons 24, same order; stock bar was 82 | `the landscape bar is 48 pt with no bottom inset`, `the stock bar on the same view is 82 pt` |
| R5/D4 split, deck and fit area stay off in landscape; unflagged body and camera page as before; portrait unchanged | `the split and the deck stay off in landscape`, `without a flagged body landscape is as before`, `portrait, the cover screen, a non-Duo and an unknown aspect give none`, unmodified duo_split_test.dart (gate 2) |
| R6 one `layout=landscape strip=true\|false` line per change | `the landscape layout prints one line per change` |
| R7 rotation and aspect change switch layouts and call onFoldChanged | `rotation switches between the crease layout and the landscape strip`, `a changed aspect adds and removes the strip` |
| Ruling Q2: strip hides while the soft keyboard shows, returns after | `a soft keyboard hides the strip and its end shows it again`, `a soft keyboard gives none` |
| D7 DUO.md row 24 | diff of docs/DUO.md |

## Gate

Exit status: command 1 exit 1 (flutter analyze exits 1 at the base too; it lists the same 16 infos, 0 errors, none new), command 2 exit 0.

| # | Command | rc |
| --- | --- | --- |
| 1 | `flutter analyze lib/mobile/duo/duo_landscape.dart lib/mobile/duo/duo_split.dart lib/mobile/duo/duo_fold.dart lib/mobile/pages/remote_page.dart lib/models/model.dart test/duo_landscape_test.dart test/duo_split_test.dart` | 1 (16 issues, same list as base without line numbers; 0 errors; 0 in new files) |
| 2 | `flutter test test/duo_split_test.dart test/duo_resolution_test.dart test/duo_deck_test.dart test/duo_status_strip_test.dart test/duo_landscape_test.dart` | 0 (99 passed: 73 old + 26 new; re-run after the review fixes) |

Red check: with `duoLandscapeFrom` returning null, 13 of the 21 new tests failed (16:9 fits, boundary, flag-off/on, strip top and rect, top padding, right inset, tap, rotation, aspect change, keyboard, log line, both real-strip tests); the other 8 new tests and every existing test in duo_split_test.dart still passed. After restoring, 21 of 21 pass.

## Review fixes

| # | Finding | Disposition |
| --- | --- | --- |
| 1 | Wiring test gap | Added `the landscape decision follows the view padding` (right inset 85, 16:10: the body shows the strip and `currentDuoLandscape(view, aspect: 1.6, padding: right 85)` is non-null; padding 0: both null; back to 85: strip returns), and `the bottom bar choice reads the live landscape view` (the `currentDuoLandscapeView` selector `getBottomAppBar` uses: true on the inner landscape view, false in portrait, on the cover screen and with no Duo report). **Coverage gap:** `CanvasModel.getSize()` cannot be driven in a test: it reads `ui.window`, which the test view does not override (a try returned 798x570 from the 800x600 host window, not the set 951x669). The `getSize` argument wiring (padding, keyboard) is checked by reading only. **Coverage gap:** the `getBottomAppBar` choice itself sits in the private page state of `remote_page.dart`, which needs a full session; only its selector is tested. |
| 2 | `_currentLand` ignores the flag | `_currentLand` returns null without `landscapeStrip`; `didUpdateWidget` recomputes `_land` on a flip and calls `onFoldChanged` after the frame if it changed. Test: `flipping the flag adds or removes the strip`. |
| 3 | Uncovered sliver under the strip | The strip's opaque backing is full width (left 0, right 0); the side insets and the 221 pt reserve moved into the inner Padding (`duoLandscapeStripInsets`; portrait values unchanged). Test `top 20 and right 85: the backing covers the full width and the content stays clear`: backing 0,0 to 951x56, content 0 to 730 (within 0 to 866), taps at x 400, 800, 900, 940 never reach the picture. |
| 4 | Late screen report does not switch the bar | `_onFold` also compares `currentDuoLandscapeView` (flag set) before and after and calls `onFoldChanged` on a change; the page's `onFoldChanged` calls `setState`, so the bar rebuilds. Test `a late inner-screen report calls onFoldChanged` (4:3, no strip, one call; a repeat report adds none). |
| 5 | Picture moves with a top padding | Line added here and in DUO.md row 24: with a top padding in landscape the picture moves from the SafeArea offset to below the strip (111 to 91 pt at padding 20); at padding 0 (the device today) it keeps its place. |

## Deviations

- Q2 (captain ruling): the strip hides while the soft keyboard shows. `duoLandscapeFrom` takes `keyboard` and returns null when it is above 0; `DuoSplitBody` reads the view insets itself (the Scaffold removes them from the body MediaQuery) and listens through `WidgetsBindingObserver.didChangeMetrics`; `duoCanvasHeight`, `currentDuoPictureOffset`, `getSize` and `_updateRect` pass the keyboard inset. One test added.
- F1 (captain ruling): bar 48 pt in total, no bottom inset, as planned.
- `dart format` re-indented the `bar` Row in `getBottomAppBar` (whitespace only; git diff -w shows 17 changed lines in remote_page.dart).
- Test names: the 26 tests are in 3 groups; plan ids L5 to a `duoLandscapeFrom` group test, W9 split into two parameterised tests, one extra test for keyboard in the decision.

## Cleanup

none
