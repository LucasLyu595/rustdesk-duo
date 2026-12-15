---
name: strip-widens-after-bar-fades-plan
description: "Plan for holding the Duo top strip's status-bar reserve for 500 ms after the top padding returns to 0, then widening over 200 ms, with the hold active on iOS only so that the eight existing tests that expect a same-frame widening pass unmodified."
metadata:
  node_type: plan
  type: project
  status: approved
  work_unit: strip-widens-after-bar-fades
  modified: 2026-12-14
generated:
  by: claude/claude-fable-5-2
  session: 95a41f32-298e-442d-bccb-b7170e07bea7
  at: 2026-12-14T18:27:46-08:00
---

# Plan: the strip widens only after the status bar has faded

Spec: `docs/dispatch-loop/strip-widens-after-bar-fades/spec.md` (approved). Base `duo-mode` at
`c03d8d738`. Paths are relative to the worktree
`/Users/lucas/rustdesk-duo/.dispatch-workspaces/strip-widens-after-bar-fades` on the MBP (`ssh mbp`).
`split` means `flutter/lib/mobile/duo/duo_split.dart`, `land` means
`flutter/lib/mobile/duo/duo_landscape.dart`, `page` means `flutter/lib/mobile/pages/remote_page.dart`
(read only), `st` means `flutter/test/duo_split_test.dart`, `lt` means
`flutter/test/duo_landscape_test.dart`. Line numbers are those at the base commit.

Never touch or stage `flutter/ios/Runner.xcodeproj/project.pbxproj` or `page`. Do not edit any
existing test file.

## What the code does today

| Fact | Where |
| --- | --- |
| The body keeps the real top padding in `_top` | `split:237`, set in `didChangeDependencies` at `split:302` (`_top = _pad.top`), the only writer |
| The portrait strip's reserve follows `_top` in the same build | `split:408`: `EdgeInsets.only(right: _top > 0 ? kDuoStatusBarItemsReserve : 0)` |
| The landscape strip's reserve follows the real padding in the same build | `split:407` calls `duoLandscapeStripInsets(_pad, reserve: ...)`; `land:66-70` uses `padding.top > 0 ? reserve : 0` |
| The insets go to a plain `Padding` around `widget.above` | `split:434-437` |
| The picture offset, the log and the landscape decision read `_top` / `_pad` | offset `split:402-404`; log `bar=` `split:368`, `pad=` `split:385`; decision `split:244-247` |
| `dispose` has no timer to cancel | `split:287-294` |
| The only production call site | `page:609-616` (`DuoSplitBody(... landscapeStrip: true ...)`), not editable in this unit |

## Finding: eight existing tests conflict with R1 as written (fork F1)

These existing tests set the top padding from > 0 to 0, pump with no duration (`pump(); pump();`,
the fake clock does not move) and then assert the full-width strip. A hold of 500 ms that is always
on makes each of them fail, and D2 forbids an edit.

| # | Test (file `st`) | Lines | The assertion that fails with an always-on hold |
| --- | --- | --- | --- |
| 1 | `crease 16:9: a status bar does not move the strip or the fit area` | `st:336-381`, called at `st:384` | `st:371-375`: after `resetPadding` the strip rect equals the first, full-width rect |
| 2 | `crease 4:3: a status bar does not move the strip or the fit area` | `st:385` | the same lines |
| 3 | `flat: a status bar does not move the strip or the fit area` | `st:386` | the same lines |
| 4 | `crease 16:9: a status bar does not move the picture` | `st:390-424`, called at `st:427` | `st:407-420`: the pads are `[0, 60, 82, 0]`; the last `0` expects width 669 |
| 5 | `crease 4:3: a status bar does not move the picture` | `st:428` | the same lines |
| 6 | `flat: a status bar does not move the picture` | `st:429` | the same lines |
| 7 | `held crease: a status bar does not move the picture` | `st:430` | the same lines |
| 8 | `bar shown: Hold Quit is as far from the items as Mission is from the left edge` | `st:448-487` | `st:477-484`: after `resetPadding` the slots are 72 pt wide and Quit ends at 622.5 |

Not affected:

- `a status bar change prints one line` (`st:520-545`) also goes 60 to 0, but it checks only the log
  lines, and the log keeps the real padding (R4). It passes with a hold if the release prints no
  line (it does not: the branch string at `split:378` does not change).
- `a top padding of 60` (`st:318-332`), `a tap in the width kept for the status bar` (`st:432-446`),
  `held crease: ... the strip or the picture` (`st:547-577`): the padding never returns to 0.
- `lt`: no test goes from a top padding > 0 to 0. Top padding is set before the mount at `lt:222`,
  `lt:258`, `lt:273` and `lt:449-454`; `lt:243-251` and `lt:291-305` change the side insets only.
  `lt:249-251` expects a changed left inset in the same frame, which limits the animation (see E4).
- `duo_resolution_test.dart`, `duo_deck_test.dart`, `duo_status_strip_test.dart`: no view padding
  change.

The plan's default (option A) satisfies D2 with no edit to an existing test. It is a design
decision the spec did not make, so the captain must rule on it before the plan is `stable`.

| Option | What | Cost |
| --- | --- | --- |
| A (planned default): the hold is on only on iOS | The hold time is `duoStatusBarFadeHoldOn(defaultTargetPlatform)`: 500 ms on iOS, zero elsewhere. `flutter test` runs with `defaultTargetPlatform == android`, so the eight tests see today's same-frame widening. The new tests run with `variant: TargetPlatformVariant.only(TargetPlatform.iOS)`. The Duo is an iOS device and the fade is iOS behavior | The eight existing tests now cover the non-iOS path for the 0-padding frame. The new suite covers the iOS path. No constraint is broken |
| B: the hold is always on | Simplest code. The eight tests get a `pump(kDuoStatusBarFadeHold)` (+ animation) before their full-width assertion | Needs a spec change: D2 and the "do not touch existing tests" constraint |
| C: opt-in constructor argument, default zero | `DuoSplitBody(statusBarFadeHold: ...)`, one added line at `page:616` | Needs the `page` constraint lifted for one line |

If the captain rules B or C, only E1's source of the hold time and the new tests' variant change;
E2 to E5 stay.

## Approach

1. **A separate held flag.** `_DuoSplitBodyState` gets `bool _reserve` (the strip keeps the
   status-bar reserve) and `Timer? _reserveTimer`. `_top` stays the real padding and keeps all its
   readers.
2. **On at once, off after the hold.** In `didChangeDependencies`: padding > 0 sets `_reserve` in
   that build and cancels the timer. A change from > 0 to 0 starts `Timer(hold)`; its callback
   clears `_reserve` with `setState`. With a zero hold `_reserve` clears in that build, with no
   timer: this is today's behavior.
3. **Only the strip insets read `_reserve`** (`split:406-408`). In landscape
   `duoLandscapeStripInsets` gets an optional `barShown` argument.
4. **R5: yes, 200 ms.** The `Padding` at `split:434` becomes an `AnimatedPadding`. Its duration is
   200 ms only in the build that the timer callback causes; in every other build it is zero, so each
   existing same-frame rect assertion keeps its result. Drop rule in E4.

## Edits

### E1. Constants and the hold time (`split`, after `kDuoStatusBarItemsReserve`, `split:56-60`)

```dart
/// How long the strip keeps [kDuoStatusBarItemsReserve] after the top padding
/// returns to 0: iOS reports the padding at the start of the status bar's
/// fade-out, and the bar's items stay visible during it.
const Duration kDuoStatusBarFadeHold = Duration(milliseconds: 500);

/// How long the strip takes to widen after the hold.
const Duration kDuoStripWiden = Duration(milliseconds: 200);

/// The hold on [platform]: only iOS fades its status bar over the app.
Duration duoStatusBarFadeHoldOn(TargetPlatform platform) =>
    platform == TargetPlatform.iOS ? kDuoStatusBarFadeHold : Duration.zero;
```

Add `import 'dart:async';` (for `Timer`). If the analyzer does not find `defaultTargetPlatform`
through `material.dart`, add `import 'package:flutter/foundation.dart' show defaultTargetPlatform;`.

### E2. State and lifecycle (`split`, `_DuoSplitBodyState`)

- Fields next to `_top` (`split:237`): `bool _reserve = false; bool _widen = false; Timer? _reserveTimer;`.
- `didChangeDependencies` (`split:296-315`): replace `_top = _pad.top;` (`split:302`) with

```dart
final wasTop = _top;
_top = _pad.top;
_holdReserve(wasTop);
```

```dart
// Keeps the strip's status-bar reserve through the bar's fade-out.
void _holdReserve(double wasTop) {
  _widen = false;
  if (_top > 0) {
    _reserveTimer?.cancel();
    _reserveTimer = null;
    _reserve = true;
    return;
  }
  if (wasTop <= 0) return; // No change to 0: a running hold keeps its end.
  _reserveTimer?.cancel();
  _reserveTimer = null;
  final hold = duoStatusBarFadeHoldOn(defaultTargetPlatform);
  if (hold == Duration.zero) {
    _reserve = false;
    return;
  }
  _reserveTimer = Timer(hold, () {
    _reserveTimer = null;
    if (!mounted) return;
    setState(() {
      _reserve = false;
      _widen = true;
    });
  });
}
```

  No `setState` is necessary in `didChangeDependencies` (a build follows it). The callback does not
  call `widget.onFoldChanged`: the split, the landscape decision and the canvas did not change (R4).
  At the first mount `wasTop` is 0, so a body that mounts with padding 0 has no reserve and no timer.
  Invariant: `_top > 0` implies `_reserve`.
- `dispose` (`split:287-294`): add `_reserveTimer?.cancel();` before `super.dispose()`.
- No change to `didUpdateWidget`, `didChangeMetrics`, `_onFold`, `_onAspect`, `_log` (`bar=` and
  `pad=` keep `_top`, `split:368`, `split:385`), `top` (`split:402-404`), the child's `Positioned`
  (`split:412-421`), `duoPictureOffset`, `currentDuoPictureOffset`, `duoCanvasHeight`,
  `duoFitAreaFrom`.

### E3. The strip insets (`split:406-408`, `land:63-70`)

```dart
final insets = land != null
    ? duoLandscapeStripInsets(_pad,
        reserve: kDuoStatusBarItemsReserve, barShown: _reserve)
    : EdgeInsets.only(right: _reserve ? kDuoStatusBarItemsReserve : 0);
```

`land:66-70` becomes (the existing call in `lt:126-137`, with no `barShown`, keeps its results):

```dart
EdgeInsets duoLandscapeStripInsets(EdgeInsets padding,
        {required double reserve, bool? barShown}) =>
    EdgeInsets.only(
        left: padding.left,
        right: max(padding.right,
            (barShown ?? padding.top > 0) ? reserve : 0));
```

Update the doc comment: `barShown` is true while the reserve is held after the bar hid.

### E4. The widening animation (`split:434-437`)

```dart
AnimatedPadding(
  padding: insets,
  duration: _widen ? kDuoStripWiden : Duration.zero,
  curve: Curves.easeOut,
  child: widget.above!,
)
```

- `_widen` is true only from the timer callback until the next `didChangeDependencies`. A squeeze
  (R2) always comes through `didChangeDependencies`, so its duration is zero: an
  `AnimationController.forward()` with a zero duration sets the end value at once, and the build
  that follows in the same frame reads it. The same is true for a side-inset change (`lt:249-251`)
  and for all builds with a zero hold (the eight tests above).
- **Drop rule.** If any existing test fails only because of the `AnimatedPadding` (a rect one frame
  late), use the plain `Padding` again, remove `_widen` and `kDuoStripWiden`, remove test H9, and
  say so in `results.md` as a deviation. R5 is optional; R1 to R4 are not.

### E5. `docs/DUO.md`, row 25

Add after row 24, in the same three columns:

`| 25 | The strip widens only after the status bar has faded: when the top padding returns to 0 (the keyboard closes), the strip keeps its squeezed width (reserve 221 pt, portrait and landscape) for 500 ms, then widens over 200 ms, so the bar's items do not cover Hold Quit during the fade. The squeeze is still immediate, and a bar that returns in the hold causes no flicker. The picture, the canvas and the \`DuoSplit:\` log use the real padding as before. The hold is on iOS only (\`duo_split.dart\`, \`duo_landscape.dart\`) | device check pending |`

(If F1 is ruled B or C, change the "iOS only" sentence.)

## New tests: `flutter/test/duo_strip_hold_test.dart`

A new file, so the existing files have an empty diff. It copies the small helpers it needs from `st`
(`_geo`, `_flat`, `_setView`, `pictureBody` with the `SafeArea` picture, `st:9-39`, `st:262-306`) and
the landscape `body` from `lt:141-164`. Each `testWidgets` below uses
`variant: TargetPlatformVariant.only(TargetPlatform.iOS)` unless it says otherwise (the variant sets
and clears `debugDefaultTargetPlatformOverride`). Fake time only: `tester.pump(Duration)`. Each test
adds `addTearDown(tester.view.resetPadding)` and ends with `expect(tester.takeException(), isNull)`.
`right` means `tester.getRect(find.byKey(aboveKey)).right`; "released" means after
`pump(1 ms)` at the hold's end, then `pump(kDuoStripWiden)`, then `pump()`.

Pending timers: the test binding fails a test when a `Timer` is still pending after it disposes the
widget tree, so each test that ends inside a hold (H3, H5) also proves the cancel in `dispose`.
H5 states it explicitly.

| # | Test name | Steps and assertions | Covers |
| --- | --- | --- | --- |
| H1 | `crease: the strip keeps the reserve for 500 ms after the bar hides` and `flat: ...` (one function, two calls: `_geo` 16:9 and `_flat` 4:3, view 669x951) | Mount with padding 0: `right == 669`. Padding 60, one `pump()`: 448. Padding 0, `pump()`: 448. `pump(300 ms)`: 448. `pump(199 ms)` (499 ms): 448. Released: 669. In every frame: the picture rect (`pictureKey`) equals its first rect, the `below` rect is unchanged, the strip's top-left is `Offset.zero` and its height is unchanged, `MediaQuery.paddingOf` at the `SafeArea` is the real padding (0 in the hold), and `onFoldChanged` was not called | R1, R4, D1 bullets 1 and 4 |
| H2 | `the bar shows: the strip squeezes in the first frame` | Padding 0 to 60, exactly one `pump()`: 448. Then 60 to 0, released (669), then 82 with one `pump()`: 448. Then 0, wait the hold, `pump(1 ms)`, `pump(100 ms)` (the widening is in progress), padding 60, one `pump()`: 448 | R2, R5 (squeeze not animated), D1 bullet 2 |
| H3 | `the bar returns within the hold: the strip never widens` | 60 to 0, `pump()`, `pump(150 ms)`; padding 60, `pump()`; then `pump(100 ms)`, `pump(300 ms)`, `pump(600 ms)`: `right == 448` at every pumped frame (the first timer does not fire). Picture rect unchanged in each frame. The test ends with the bar shown | R3, D1 bullets 3 and 4 |
| H4 | `a second drop restarts the hold` | 60 to 0, `pump(300 ms)`; 60, `pump()`; 0, `pump()`; `pump(300 ms)` (600 ms after the first drop): 448; `pump(199 ms)`: 448; released: 669 | R3 (restart from the last change to 0) |
| H5 | `a dependency change with the padding still 0 keeps the hold's end` | 60 to 0, `pump(300 ms)`; set `FakeViewPadding(bottom: 10)`, `pump()`: 448; `pump(199 ms)`: 448; released: 669 | R1 (the hold counts from the change to 0) |
| H6 | `disposing the body during a hold leaves no timer` | 60 to 0, `pump()`, `pump(100 ms)`; `pumpWidget(const SizedBox())`; `pump(1 s)`; `takeException()` is null; `tester.binding.transientCallbackCount == 0`. A comment states that the binding's end-of-test check is the pending-timer assertion | R6, D1 bullet 5 |
| H7 | `landscape: the top-bar reserve is held too` | View 951x669, `_flat`, `landscapeStrip: true`, 16:9. Mount with `FakeViewPadding(top: 20, right: 85)`: `right == 730`. Padding `FakeViewPadding(right: 85)`, `pump()`: 730; `pump(499 ms)`: 730; released: 866. Picture rect unchanged in every frame; `onFoldChanged` not called | R1 (landscape), R4 |
| H8 | `the log follows the real padding during the hold` | Capture `debugPrint` as `st:523-544`. Mount, padding 60, `pump()`, padding 0, `pump()`: three `DuoSplit:` lines, the third has `bar=hidden` and `pad=0.0`, before any time passes. Released: still three lines | R4 |
| H9 | `after the hold the strip widens in at most 250 ms` | 60 to 0, `pump()`, `pump(500 ms)`, `pump(100 ms)`: `448 < right < 669`; `pump(kDuoStripWiden)`: 669. Also `expect(kDuoStripWiden, lessThanOrEqualTo(const Duration(milliseconds: 250)))` | R5 |
| H10 | `Hold Quit stays clear of the bar's items through the hold` | The real `DuoStatusStrip` as `st:455-466`, mounted with padding 82. `slot('quit').right <= 448 - 14`. Padding 0: the same bound right after, at 300 ms and at 499 ms. Released: `slot('quit').right > 448` and all eight slots have one width. End with `pumpWidget(const SizedBox())` (the strip's clock timer, as `st:486`) | R1 (the reported fault, `s6.png`) |
| H11 | `not iOS: the strip widens in the same frame` (no variant) | 60 to 0, `pump()`, `pump()`: 669. No time passes | F1 option A, D2 |
| H12 | `test`: `the hold is 500 ms on iOS and zero elsewhere` | `duoStatusBarFadeHoldOn(TargetPlatform.iOS) == const Duration(milliseconds: 500)`, `== kDuoStatusBarFadeHold`; zero for each other `TargetPlatform` value | R1, F1 option A |
| H13 | `test`: `landscape insets: a held reserve without a top padding` | `duoLandscapeStripInsets(const EdgeInsets.only(right: 85), reserve: 221, barShown: true).right == 221`; with `barShown: false` and `top: 20` it is 85; with no `barShown` the results equal `lt:126-137` | R1 (landscape), E3 |

14 new tests (H1 counts two). If a width in H10 differs on the iOS variant, keep the relative
bounds given; do not copy the absolute 72 / 622.5 from `st`.

## Requirement map

| Item | Edit | Tests |
| --- | --- | --- |
| R1 hold 500 ms, reserve only | E1, E2, E3 | H1, H5, H7, H10, H12, H13 |
| R2 squeeze at once | E2 (`_top > 0` branch), E4 (zero duration) | H2, existing `st:358-364`, `st:407-420` |
| R3 no flicker, restart | E2 (cancel on > 0, new timer on each change to 0) | H3, H4 |
| R4 the rest follows the real padding | E2 (`_top` and its readers unchanged) | H1, H3, H7 (picture rect, `onFoldChanged`), H8, existing `st:520-545` |
| R5 widening at most 250 ms | E1 (`kDuoStripWiden` 200 ms), E4 | H9, H2 |
| R6 lifecycle | E2 (`dispose`, `mounted` check) | H6, and the binding's pending-timer check in each test |
| D1 | new file | H1, H2, H3, H6 (+ H4 to H13) |
| D2 existing tests unmodified | F1 option A; E4 zero duration | H11; the gate's `git diff` line; the eight tests in the finding |
| D3 analyze + focused gate | | the gate below |
| D4 DUO.md row 25 | E5 | |

## Files touched

- `flutter/lib/mobile/duo/duo_split.dart` (E1, E2, E3, E4)
- `flutter/lib/mobile/duo/duo_landscape.dart` (E3)
- `flutter/test/duo_strip_hold_test.dart` (new)
- `docs/DUO.md` (E5)
- `docs/dispatch-loop/strip-widens-after-bar-fades/results.md` (the implementer's results)

## Focused gate

This repo has no `scripts/reading_suites.py` and no `scripts/tests/`, so there is no
`reading_suites.py` check line and no scratch-git or selftest-coverage lint to add. The suites are
those the spec names (D3) plus the new file. The worktree has no `flutter/.dart_tool` and no
`flutter/lib/generated_bridge*.dart` (checked by the planner). Prepare once:
`bash /Users/lucas/rustdesk-duo/duo/prep-worktree.sh /Users/lucas/rustdesk-duo/.dispatch-workspaces/strip-widens-after-bar-fades`,
then `flutter pub get` in the worktree's `flutter/`. Run over `ssh mbp`, in
`/Users/lucas/rustdesk-duo/.dispatch-workspaces/strip-widens-after-bar-fades/flutter`, with
`/Users/lucas/development/flutter/bin` on `PATH`:

```bash
flutter analyze lib/mobile/duo/duo_split.dart lib/mobile/duo/duo_landscape.dart test/duo_strip_hold_test.dart
flutter test test/duo_split_test.dart test/duo_resolution_test.dart test/duo_deck_test.dart test/duo_status_strip_test.dart test/duo_landscape_test.dart test/duo_strip_hold_test.dart
git -C .. diff --stat c03d8d738 -- flutter/test/duo_split_test.dart flutter/test/duo_landscape_test.dart flutter/test/duo_resolution_test.dart flutter/test/duo_deck_test.dart flutter/test/duo_status_strip_test.dart flutter/lib/mobile/pages/remote_page.dart flutter/ios/Runner.xcodeproj/project.pbxproj
git -C .. status --short
```

Baseline: the planner did not run the suites (the worktree is not prepared, and the planner writes
only this file). Before any edit, the implementer runs the first two commands without the new file
and saves the analyze list and the test count outside the worktree.

Pass conditions:

- Analyze: the same issue list as the baseline for `duo_split.dart` and `duo_landscape.dart` (line
  numbers aside), 0 issues in the new file. Judge by the list: at the previous unit's base, analyze
  exited non-zero on old issues.
- Test: exit 0; the baseline count plus 14 new tests.
- The `git diff --stat` line prints nothing (no existing test, `remote_page.dart` or `project.pbxproj`
  changed).
- Status: only the files in "Files touched"; `generated_bridge*.dart`, `pubspec.lock` and
  `project.pbxproj` are not staged.

Do not run the full suite. Builds, installs and the device check are the captain's.

## Forks and open questions

**F1 (needs the captain's ruling; the plan has a default).** See the finding above. Default A: the
hold is on only on iOS.

**Q1. Is 500 ms enough on the device?** The spec sets 500 ms from "a few hundred ms". The plan
measures the hold from the padding change, not from the fade's end. The device check for row 25
answers it; `kDuoStatusBarFadeHold` is one constant.

**Q2. The widening adds 200 ms.** The strip has its full width 700 ms after the padding change.
Hold Quit moves under the finger for 200 ms. If the captain wants no movement, apply E4's drop rule.

## Risks

- **Intermediate padding values.** If iOS reports the top padding in steps during the fade
  (for example 82, 40, 0), the hold starts at the first 0. Each value > 0 keeps the reserve.
- **A hold across a rotation.** The timer survives a view size change. In landscape the held reserve
  applies through `barShown` (H7 covers the landscape side; the rotation in a hold is not tested).
- **`AnimatedPadding` with a zero duration.** The same-frame result is from the framework's
  `AnimationController` code, not from a run by the planner. The existing suites check it
  (`lt:249-251`, `st:358-364`, the eight tests); E4's drop rule applies if it is false.
- **The main checkout moved.** `/Users/lucas/rustdesk-duo` is at `a55b6cd36`, which changes only
  `remote_page.dart` relative to `c03d8d738`. The unit does not touch that file.

## Out of plan

No change to `remote_page.dart`, `project.pbxproj`, `duo_fold.dart`, `duo_status_strip.dart`, the
split and landscape decisions, the canvas, the log, or any existing test. No build or install.


## Captain rulings (plan review, 2026-12-14)

Reviewed against the spec by the captain (claude-opus-5-5). Approved with these rulings:

- **F1: option C.** Add an opt-in constructor argument on `DuoSplitBody` (for example `holdStatusReserve`, default false) and set it to true in the one production caller, `_duoSplit` in `flutter/lib/mobile/pages/remote_page.dart` (one line). The spec constraint "do not touch remote_page.dart" is lifted for that one line only; the landscape bar commits it guarded are merged, and the worktree is fast-forwarded to duo-mode `fbdc5df4a`. The eight existing tests keep the default (no hold) and pass unmodified, so D2 holds as written; the new tests set the flag. No platform gate (option A is dropped): the hold applies on every platform when the flag is on.
- **Q1:** accepted. 500 ms from the padding change; the device check for row 25 confirms it.
- **Q2:** accepted. Keep the 200 ms widening animation (R5), with the plan's drop rule if it breaks an existing test.
- The base is now `fbdc5df4a` (not `c03d8d738`); line numbers in `remote_page.dart` and `duo_landscape.dart` moved, so re-read before editing.
