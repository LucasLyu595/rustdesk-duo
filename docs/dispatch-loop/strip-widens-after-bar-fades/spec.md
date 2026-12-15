---
name: strip-widens-after-bar-fades-spec
description: "When the iOS status bar hides on the Duo, the top strip keeps its squeezed width until the bar has faded out, so the bar's items never cover Hold Quit during the fade."
metadata:
  node_type: spec
  type: project
  work_type: code
  status: approved
  work_unit: strip-widens-after-bar-fades
  modified: 2026-12-14
generated:
  by: claude/claude-opus-5-5
  session: 95a41f32-298e-442d-bccb-b7170e07bea7
  at: 2026-12-14T18:25:00-08:00
---

# Spec: the strip widens only after the status bar has faded

Repo: MBP `/Users/lucas/rustdesk-duo`, branch `duo-mode`. Unit worktree
`/Users/lucas/rustdesk-duo/.dispatch-workspaces/strip-widens-after-bar-fades` (base `c03d8d738`).

## Why

Device check 2026-12-14 (unfolded Duo, portrait, session to the M4): when the soft keyboard closes, iOS hides the
status bar with a fade of a few hundred ms. `DuoSplitBody` (`flutter/lib/mobile/duo/duo_split.dart`) reads the top
padding in `didChangeDependencies` (`_top = _pad.top`) and drops the strip's right reserve
(`kDuoStatusBarItemsReserve`, 221 pt) in the same frame the padding becomes 0. The strip widens at once while the bar
is still visible, so for under a second the bar's Wi-Fi ring and the GSW/MEM pill cover the strip's Hold Quit button
(screenshot `s6.png` next to this spec). Lucas asked to fix it ("Yes, fix it").

## Required behavior

R1. **Delay the widening.** When the top padding goes from > 0 to 0, the strip keeps the status-bar reserve for a hold
time `kDuoStatusBarFadeHold` (new constant, 500 ms), then releases it. Only the reserve (the strip content's right end
in portrait, and the same reserve in the landscape strip when top padding > 0) is delayed.

R2. **Squeeze at once.** When the top padding goes from 0 to > 0, the reserve applies in that same build, as today.

R3. **No flicker.** If the padding returns to > 0 within the hold, the reserve never drops (no widen-then-squeeze).
Repeated changes restart the hold from the last change to 0.

R4. **Everything else follows the real padding at once.** The picture child's offset (`duoPictureOffset` /
landscape `pictureTop - _top`), the canvas height, the landscape decision, and the `DuoSplit:` log's `bar=` value use
the real current padding with no delay, exactly as today. (Since row 23 the picture does not move with the padding;
this must stay true.)

R5. **Optional smoothness.** After the hold, the widening may animate over at most 250 ms (for example
`AnimatedPadding`); squeezing must not be slower than one frame (R2).

R6. **Lifecycle.** A pending hold timer is cancelled in `dispose`; no setState after dispose; no timer leaks in tests.

## Done when

D1. Widget tests (fake time, `tester.pump(Duration)`) in `flutter/test/duo_split_test.dart` or a new test file, on the
existing portrait crease/flat Duo views:
- padding 60 → 0: right after, and at 300 ms and 499 ms, the strip content still ends at the squeezed edge
  (448 pt on the 669 pt view, as the existing tests measure); after 500 ms (+ any animation) it ends at the full width;
- padding 0 → 60: squeezed in the first pumped frame;
- 60 → 0 → 60 within 300 ms: never full width at any pumped frame;
- the picture child rect is unchanged in every frame of these sequences;
- disposing the body during a pending hold throws nothing and leaves no pending timers.

D2. Existing tests pass unmodified (where an existing test changes padding to 0 and then checks the full-width strip
in the same frame, it must keep passing: if one does, report it and pump past the hold only in a NEW test; do not edit
existing tests — if an existing test truly conflicts with R1, stop and report).

D3. `flutter analyze` on the touched files: no new issue. Focused gate: `flutter test test/duo_split_test.dart
test/duo_resolution_test.dart test/duo_deck_test.dart test/duo_status_strip_test.dart test/duo_landscape_test.dart`
(+ any new file), exit 0.

D4. `docs/DUO.md` gains row 25 in the table style of rows 21-24, "device check pending" until the captain checks it.

## Constraints

Flutter app only, `lib/mobile/duo/` (+ tests, DUO.md). Do not touch `remote_page.dart` (another change landed there),
`project.pbxproj`, or existing tests. No builds or installs.
