---
name: duo-picture-ignores-status-bar-plan
description: "Plan for keeping the Duo picture's top and bottom at the split's pictureTop and pictureBottom for any status bar height, with a negative child offset, a padding-free canvas height in the strip layouts, an opaque full-width strip backing, a 221 pt status-bar reserve with a width-dependent strip side padding, and widget tests that measure the box inside the child's SafeArea and the shortcut slots."
metadata:
  node_type: plan
  type: project
  status: stable
  work_unit: duo-picture-ignores-status-bar
  modified: 2026-12-03
generated:
  by: claude/claude-fable-5-2
  session: 36bc1b01-f874-4ba4-ad49-cf63f853ac03
  at: 2026-12-03T04:31:29-08:00
---

# Plan: the picture ignores the status bar

Spec: `docs/dispatch-loop/duo-picture-ignores-status-bar/spec.md` (stable). Base `duo-mode` at
`5705f9d07`. Paths are relative to the worktree
`/Users/lucas/rustdesk-duo/.dispatch-workspaces/duo-picture-ignores-status-bar`. `split` means
`flutter/lib/mobile/duo/duo_split.dart`, `strip` means
`flutter/lib/mobile/duo/duo_status_strip.dart`, `page` means
`flutter/lib/mobile/pages/remote_page.dart`. Line numbers are those at the base commit.

## Approach

The page's child puts its canvas at child-local `y = padding.top` (its own `SafeArea`,
`page:567`). To put the canvas at the view's `pictureTop`, the child must start at
`pictureTop - padding.top`, also when that is below 0. The part above the view's top holds only
the `SafeArea` inset; the body's `Stack` clips it. The canvas height then is
`pictureBottom - pictureTop`, without the padding. For R6 the reserve constant becomes 221 and
the strip widget computes its side padding from its width. Only `split`, `strip` and
`flutter/test/duo_split_test.dart` change:

| Caller | Why it needs no edit |
| --- | --- |
| `flutter/lib/models/model.dart:2373` (`getSize`) | calls `duoCanvasHeight` with the same signature |
| `page:1135` (`_updateRect`) | subtracts `duoPictureOffset` from a global `y`; with a negative offset the result is still child-local |
| `flutter/lib/models/input_model.dart:1937-1947` | subtracts `padding.top` from the child-local position; the canvas is at child-local `padding.top` in old and new code |
| `model.dart:2380` (`getAdjustY`) | works on the child-local key-help rect and `padding.top`; no view coordinate |

## Edits in `flutter/lib/mobile/duo/duo_split.dart`

### E1. `duoPictureOffset` (`split:108-110`)

Old:

```dart
/// How far below the view's top the picture child starts.
double duoPictureOffset(DuoSplit? split, double paddingTop) =>
    split == null ? 0 : max(0, split.pictureTop - paddingTop);
```

New:

```dart
/// Where the picture child starts, from the view's top. The child insets its
/// canvas by [paddingTop], so below a top strip the child starts that much
/// above [DuoSplit.pictureTop]; the result is negative when the padding is
/// the larger. 0 without a strip.
double duoPictureOffset(DuoSplit? split, double paddingTop) =>
    split == null || split.pictureTop <= 0 ? 0 : split.pictureTop - paddingTop;
```

Fallback (`pictureTop == 0`): old `max(0, 0 - paddingTop)` is 0, new is 0.

### E2. `duoCanvasHeight` (`split:344-352`)

Old:

```dart
  final split = currentDuoSplit(viewSize, aspect: aspect);
  if (split == null) return h;
  return max(
      0, min(h, split.pictureBottom - max(split.pictureTop, paddingTop)));
```

New (signature and the first two lines do not change):

```dart
  final split = currentDuoSplit(viewSize, aspect: aspect);
  if (split == null) return h;
  final top = split.pictureTop > 0 ? split.pictureTop : paddingTop;
  return max(0, min(h, split.pictureBottom - top));
```

Change the doc comment to: "The canvas height to use: [h] without a split, else capped to the
picture area. Below a top strip the cap does not depend on [paddingTop]." Fallback: old
`max(0, paddingTop)` is `paddingTop`, so the value does not change.

### E3. `_DuoSplitBodyState.build` (`split:305-321`)

The child's `Positioned` keeps its code: `top: top` and
`height: max(0.0, (split == null ? height : min(split.pictureBottom, height)) - top)`. With a
negative `top` the height becomes `pictureBottom - top`, which R1 wants. `Stack.clipBehavior`
has the default `Clip.hardEdge`, and `RenderStack` clips when a child goes outside its box, so
the part above `y = 0` is not painted. `RenderBox.hitTest` rejects a position outside the
`Stack`, so that part gets no pointer. Do not pass `clipBehavior`; add one comment line above
the child's `Positioned`: `// A negative top is clipped by the Stack (Clip.hardEdge).`

Old strip block:

```dart
          if (widget.above != null && stripHeight >= kDuoStripMinExtent)
            Positioned(
                top: 0,
                left: 0,
                right: _top > 0 ? kDuoStatusBarItemsReserve : 0,
                height: stripHeight,
                child: widget.above!),
```

New:

```dart
          if (stripHeight > 0)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: stripHeight,
              // Opaque: hides the child's inset under the strip and takes
              // the taps in the width kept free for the status bar.
              child: ColoredBox(
                color: Colors.black,
                child: widget.above != null && stripHeight >= kDuoStripMinExtent
                    ? Padding(
                        padding: EdgeInsets.only(
                            right: _top > 0 ? kDuoStatusBarItemsReserve : 0),
                        child: widget.above!,
                      )
                    : null,
              ),
            ),
```

The `Positioned` gives the `ColoredBox` tight constraints 669 x `pictureTop`; the `Padding`
gives `above` tight constraints (669 or 448) x `pictureTop` at (0, 0). So the rect of `above`
is the one of `799a561db` but for the new reserve (E4). `ColoredBox` hit-tests as `HitTestBehavior.opaque` (Flutter's
`_RenderColoredBox`), and the strip comes after the child in the `Stack`, so a tap in the
backing stops there.

Design choice (inside R4, flagged for the captain): the backing shows in each strip layout
(`pictureTop > 0`), also without `above` or with a strip below 24 pt. Without it, a shown bar
would show the child's inset (canvas color) above the picture in those cases. With the bar
hidden the area is black in old and new code.

`_log` and its call do not change. The `DuoSplit:` line keeps its fields; `offset=` prints the
new offset (for example `offset=-2.8 pad=82.0`). `_top`, `didChangeDependencies`, `_onFold`,
`_onAspect` and the deck's `Positioned` do not change.

### E4. `kDuoStatusBarItemsReserve` (`split:55-57`), R6

```dart
/// The width kept free at the strip's right end while the status bar shows:
/// iOS draws the bar's items there, and gives no frame for them. The worst
/// case seen starts at 448 pt of the 669 pt inner view (Focus, clock, Wi-Fi
/// ring, live activity, and room for a cellular icon).
const double kDuoStatusBarItemsReserve = 221;
```

## Edit in `flutter/lib/mobile/duo/duo_status_strip.dart` (side padding only), R6

Add above `_DuoStatusStripState` (no new import; `num.clamp` is enough, and an unbounded width
gives 40):

```dart
/// The strip's side padding: 40 pt, less when the width cannot hold eight
/// shortcut slots of 52.5 pt beside it, never below 0.
double _sidePadding(double width) => ((width - 420) / 2).clamp(0.0, 40.0);
```

`_status` (`strip:99-110`) gets the padding as a second argument:
`Widget _status(double fontSize, double side)` with
`padding: EdgeInsets.symmetric(horizontal: side)` (not `const`). `build` (`strip:112-127`)
becomes one `LayoutBuilder`, so the status line without a sender also knows its width:

```dart
  @override
  Widget build(BuildContext context) {
    final send = widget.send;
    return LayoutBuilder(builder: (context, constraints) {
      final side = _sidePadding(constraints.maxWidth);
      final h = constraints.maxHeight;
      if (send == null || h < kDuoShortcutMinExtent) return _status(12, side);
      return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        SizedBox(height: 16, child: _status(11, side)),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: side),
          child: DuoShortcutRow(send: send, height: (h - 16).clamp(40.0, 48.0)),
        ),
      ]);
    });
  }
```

`duo_shortcuts.dart` does not change: `DuoShortcutRow` keeps `slot = min(72, width / count)`
and the 8 x 52 = 416 limit.

| Strip width | Side padding | Row width | Buttons | Slot | Row from / to |
| --- | --- | --- | --- | --- | --- |
| 669 (bar hidden) | min(40, 124.5) = 40 | 589 | 8 (589 >= 416) | min(72, 73.625) = 72 | (669 - 576) / 2 = 46.5 / 622.5 |
| 448 (bar shown) | min(40, 14) = 14 | 420 | 8 (420 >= 416) | 52.5 | 14 / 434 |
| 448, old code | 40 | 368 | 5 (368 < 416) | 72 | 44 / 404 |

So at 448 Mission's slot starts at 14 and Hold Quit's slot ends at 434 = 448 - 14. All values
at 448 (14, 420, 52.5) are exact in binary.

Run `dart format` on `split`, `strip` and `flutter/test/duo_split_test.dart` only.

## Numbers

View 669 x 951, band top 455.5. `pictureTop`: 16:9 is 455.5 - 669 / (16/9) = 455.5 - 376.3125 =
79.1875; 4:3 is max(56, 455.5 - 501.75) = 56; flat 4:3 is 60 with bottom
min(60 + 501.75, 570.6) = 561.75.

| Layout | `pictureTop` | `pictureBottom` | Offset at pad 0 / 60 / 82 | Child height at 82 | Canvas height |
| --- | --- | --- | --- | --- | --- |
| Crease 16:9 (also held) | 79.1875 | 455.5 | 79.1875 / 19.1875 / -2.8125 | 458.3125 | 376.3125 |
| Crease 4:3 | 56 | 455.5 | 56 / -4 / -26 | 481.5 | 399.5 |
| Flat 4:3 | 60 | 561.75 | 60 / 0 / -22 | 583.75 | 501.75 |

Old code at pad 82 put the canvas top at 82 in all rows (offset 0 plus the inset 82), and at
pad 60 in the 4:3 crease row at 60, not 56.

## Test edits in `flutter/test/duo_split_test.dart`

### T1. Existing expectations that change

| Test (line) | Old | New | Arithmetic |
| --- | --- | --- | --- |
| `staysUnderTheStatusBar`, child top at padding 60 (345-346) | `closeTo(stripHeight > 60 ? stripHeight - 60 : 0, 0.001)` | `closeTo(stripHeight - 60, 0.001)` | 16:9: 19.1875 (same); 4:3: 56 - 60 = -4 (was 0); flat: 0 (same) |
| `a top padding of 60: the strip stays at the top` (305) | `strip.width` 509 | 448 | 669 - 221 |
| `staysUnderTheStatusBar`, strip rect at padding 60 (341-342) | `Rect.fromLTWH(0, 0, 509, strip.height)` | `Rect.fromLTWH(0, 0, 448, strip.height)` | 669 - 221 |
| held crease (449-450) | `Rect.fromLTWH(0, 0, 509, strip.height)` | `Rect.fromLTWH(0, 0, 448, strip.height)` | 669 - 221 |
| `the squeezed strip keeps its eight buttons` (373, 390-391) | box `width: 509`; `r.left >= 40`; `r.right <= 469` | box `width: 448`; `r.left >= 14`; `r.right <= 434` | side padding 14; row 14 to 434. `r.width >= 36` stays (52.5). On old `strip` this test now fails: 5 buttons. |
| `duoCanvasHeight caps ...` (566-567) | `duoCanvasHeight(900, 100, view, aspect: 16 / 9)` is `closeTo(355.5, 0.01)` | `closeTo(376.31, 0.01)` | 455.5 - 79.1875 = 376.3125 |
| Same test (569) | `duoCanvasHeight(900, 500, view)` is 0 | 399.5 | crease, no aspect: 455.5 - 56; the padding does not count. The spec's D2 does not name this line; it follows from R2. |

New lines in the same test: after line 567,
`expect(duoCanvasHeight(900, 82, view, aspect: 16 / 9), closeTo(376.31, 0.01));` (D2; old code
gives 373.5). After the cover line 575-576,
`expect(duoCanvasHeight(900, 500, const Size(466, 678)), 0);` (fallback, 305.1 - 500 clamped;
it keeps the clamp covered). The other lines keep their values: 900; 501.75; 399.5
(`duoCanvasHeight(900, 50, view)`: 455.5 - 56); 376.31; 300; 255.1 (305.1 - 50); 900.

No other expectation changes. `a top padding of 60` keeps height 79.1875, child top
19.1875 and bottom 455.5. The held-crease test (425-455) keeps its deck rect, bottom and fit
area. The tests without
`above` find no `ColoredBox`, so the backing does not touch them. The two log tests keep their
`contains` strings.

`flutter/test/duo_status_strip_test.dart` needs no edit. Each test there pumps the strip 669
wide (or 800 for the first test), so the side padding stays 40:
`the row shows eight buttons ...` keeps `r.left >= 40` and `r.right <= 629` (row 46.5 to 622.5,
slot 72); the taps, the long press, the 60 pt and 40 pt heights and the no-sender case do not
depend on the padding. If gate 1 shows a failure there, stop and report; do not change a value.

### T2. New helper and tests (D1), in the group `the strip always shows`

Add after the `rects` helper (line 283). The child is like the page: a pointer listener
outside a `SafeArea`.

```dart
    const pictureKey = Key('picture');

    Widget pictureBody(
            {required double aspect,
            VoidCallback? onFoldChanged,
            VoidCallback? onChildDown,
            Widget above = const SizedBox.expand(key: aboveKey)}) =>
        Directionality(
          textDirection: TextDirection.ltr,
          child: DuoSplitBody(
            aspect: () => aspect,
            onFoldChanged: onFoldChanged,
            above: above,
            below: const SizedBox.expand(key: belowKey),
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (_) => onChildDown?.call(),
              child: const SafeArea(child: SizedBox.expand(key: pictureKey)),
            ),
          ),
        );
```

Add after the `staysUnderTheStatusBar` calls (line 365):

```dart
    void pictureStays(String name, double aspect, double top, double bottom,
        {bool flat = false, bool held = false}) {
      testWidgets('$name: a status bar does not move the picture',
          (tester) async {
        _setView(tester, const Size(669, 951));
        addTearDown(tester.view.resetPadding);
        var changes = 0;
        DuoFold.instance.update(flat ? _flat() : _geo());
        await tester.pumpWidget(
            pictureBody(aspect: aspect, onFoldChanged: () => changes++));
        if (held) {
          DuoFold.instance.update(const DuoGeometry(
              posture: DuoPosture.open,
              screen: DuoScreen.unknown,
              hinge: null,
              hingeAngle: null));
          await tester.pump();
        }
        final picture = find.byKey(pictureKey);
        for (final pad in [0.0, 60.0, 82.0, 0.0]) {
          tester.view.padding = FakeViewPadding(top: pad);
          await tester.pump();
          await tester.pump();
          expect(MediaQuery.paddingOf(tester.element(picture)).top, pad);
          final r = tester.getRect(picture);
          expect(r.left, 0, reason: 'pad $pad');
          expect(r.right, 669, reason: 'pad $pad');
          expect(r.top, closeTo(top, 0.001), reason: 'pad $pad');
          expect(r.bottom, closeTo(bottom, 0.001), reason: 'pad $pad');
          expect(tester.getRect(find.byKey(aboveKey)),
              Rect.fromLTWH(0, 0, pad > 0 ? 448 : 669, top));
          expect(changes, 0, reason: 'pad $pad');
        }
        expect(tester.takeException(), isNull);
      });
    }

    pictureStays('crease 16:9', 16 / 9, 79.1875, 455.5);
    pictureStays('crease 4:3', 4 / 3, 56, 455.5);
    pictureStays('flat', 4 / 3, 60, 561.75, flat: true);
    pictureStays('held crease', 16 / 9, 79.1875, 455.5, held: true);

    testWidgets('a tap in the width kept for the status bar stops at the strip',
        (tester) async {
      _setView(tester, const Size(669, 951));
      addTearDown(tester.view.resetPadding);
      tester.view.padding = const FakeViewPadding(top: 82);
      var taps = 0;
      DuoFold.instance.update(_geo());
      await tester
          .pumpWidget(pictureBody(aspect: 16 / 9, onChildDown: () => taps++));
      expect(tester.getRect(find.byKey(aboveKey)).right, 448);
      await tester.tapAt(const Offset(600, 20));
      expect(taps, 0);
      await tester.tapAt(const Offset(600, 200));
      expect(taps, 1);
    });

    testWidgets('bar shown: Hold Quit is as far from the items as Mission is '
        'from the left edge', (tester) async {
      _setView(tester, const Size(669, 951));
      addTearDown(tester.view.resetPadding);
      tester.view.padding = const FakeViewPadding(top: 82);
      DuoFold.instance.update(_geo());
      await tester.pumpWidget(pictureBody(
        aspect: 16 / 9,
        above: DuoStatusStrip(
          key: aboveKey,
          now: () => DateTime(2026, 11, 22, 9, 5),
          send: (name,
              {required alt,
              required ctrl,
              required shift,
              required command}) {},
        ),
      ));
      Rect slot(String id) =>
          tester.getRect(find.byKey(Key('duo-shortcut-$id')));
      expect(tester.getRect(find.byKey(aboveKey)).right, 448);
      for (final s in kDuoShortcuts) {
        expect(find.byKey(Key('duo-shortcut-${s.id}')), findsOneWidget);
        expect(slot(s.id).width, closeTo(52.5, 0.001), reason: s.id);
      }
      expect(slot('mission').left, closeTo(448 - slot('quit').right, 0.001));
      expect(slot('quit').right, lessThanOrEqualTo(448 - 14));

      tester.view.resetPadding();
      await tester.pump();
      await tester.pump();
      for (final s in kDuoShortcuts) {
        expect(slot(s.id).width, closeTo(72, 0.001), reason: s.id);
      }
      expect(slot('mission').left, closeTo(46.5, 0.001));
      expect(slot('quit').right, closeTo(622.5, 0.001));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
```

Notes for the implementer:

- The rect is `Rect.fromLTRB(0, pictureTop, 669, pictureBottom)`. Left and right are compared
  exactly. Top and bottom use `closeTo(..., 0.001)`: `(pictureTop - 82) + 82` and
  `669 / (16 / 9)` are float results and can differ from the literal in the last bit. If the
  `above` rect check fails for that reason only in the 16:9 cases, compare its `height` with
  `closeTo(top, 0.001)` and its `topLeft` and `width` exactly; change nothing else.
- The `MediaQuery.paddingOf` check proves that the padding reached the child, so a pass is not
  an accident. The device pixel ratio is 1, so the padding is in logical points.
- The second tap (600, 200) is the positive control: it is inside the picture
  (79.19 to 455.5), so the counter works. `tapAt` gives no hit-test warning.
- The last test is D2a. The last pump disposes the strip's timer, as the strip tests do. On
  the old code the strip is 509 wide with 40 pt padding (8 slots of 53.625 from 40 to 469),
  so the `right` check fails first (509, not 448).
- The tests name no new symbol (448, 14 and 434 are literals), so they compile against the old
  `split` and `strip`.

## Gates

Run on the MBP in the worktree. The git-ignored `flutter/lib/generated_bridge.dart` and
`flutter/lib/generated_bridge.freezed.dart` are already copied into the worktree; do not make
them again and do not stage them. Never stage `flutter/ios/Runner.xcodeproj/project.pbxproj`.

1. Focused: `cd flutter && flutter test test/duo_split_test.dart test/duo_resolution_test.dart test/duo_deck_test.dart test/duo_status_strip_test.dart`
2. Analyze: `cd flutter && flutter analyze lib/mobile/duo test/duo_split_test.dart` must give no
   new issue against the base. Record the base count first (run it before the first edit, or on
   a `git stash` of the three files) if it is not zero.
3. Red check (D1), with the edits not yet committed:
   for `f` in `duo_split.dart` and `duo_status_strip.dart`:
   `cp flutter/lib/mobile/duo/$f "$TMPDIR/$f.new"`, then
   `git show HEAD:flutter/lib/mobile/duo/$f > flutter/lib/mobile/duo/$f`;
   then `cd flutter && flutter test test/duo_split_test.dart`. Expected failures, each a test
   failure and none a compile error: the four `a status bar does not move the picture`
   cases (16:9 and held at pad 82: top 82, not 79.1875; 4:3 at pad 60: top 60, not 56; flat at
   pad 82: top 82, not 60), the tap test (`taps` is 1), `crease 4:3: a status bar does not move
   the strip or the fit area` (child top 0, not -4), `duoCanvasHeight caps ...` (355.5), the
   D2a test (strip right 509, not 448), each test with a 448 strip rect (509), and the
   eight-button test (5 buttons at 448: `getRect` finds no `duo-shortcut-copy`).
   Then copy both `.new` files back, confirm with `git diff --stat` that `split` and `strip`
   show the edits again, and run gate 1 again; it must pass.
   Record the failing output in `results.md` during the check.
4. Closing (D3): `cd flutter && flutter test test/duo_*_test.dart` and gate 2 again.

This unit touches nothing under `scripts/tests/`, so the kernel's scratch-git and selftest
lints do not apply.

## Requirement to test map

| Req | Test |
| --- | --- |
| R1 | T2 `pictureStays` (four layouts, padding 0, 60, 82, 0: inner box top and bottom); T1 child top `stripHeight - 60` (the `Positioned` uses the offset as is, -4 for 4:3) |
| R2 | T1 `duoCanvasHeight`: 376.31 at padding 82 and 100, 399.5 at padding 500 (strip layouts); 255.1 and the new 0 on the cover, 900 without a split (fallback unchanged) |
| R3 | No code outside `split` changes (table in Approach). T2 shows the canvas box at child-local `padding.top`: its global top is `pictureTop` while the child starts at `pictureTop - padding.top`. `_updateRect` has no unit test; see Risks. |
| R4 | T2 `above` rect (0, 0, 669 or 448, `pictureTop`) at each padding; the `staysUnderTheStatusBar`, padding-60 and held-crease strip rects (top, height, full width without the bar); T2 tap test (backing takes the tap at x = 600) |
| R6 | T1 strip width 448 in four tests; T1 eight buttons in 448 x 79 between 14 and 434; T2 D2a test (52.5 pt slots, Mission left = 448 - Hold Quit right, 72 pt slots from 46.5 to 622.5 without the bar); the unchanged `duo_status_strip_test.dart` (padding 40 at 669) |
| R5 | Unchanged tests: landscape and non-Duo, `no usable band`, cover latch, `a report without the crease`, rotation, both log tests, fit area in `staysUnderTheStatusBar` and `duo_resolution_test.dart`, `duo_deck_test.dart`; T2 `changes` is 0 (held crease included) |
| D1 | T2 `pictureStays`; gate 3 |
| D2 | T1 (82 line, 355.5 line); T2 tap test |
| D2a | T2 `bar shown: Hold Quit is as far ...`; T1 eight-button test at 448 |
| D3 | Gates 2 and 4 |

## Risks

| Risk | Handling |
| --- | --- |
| The child's `Overlay` (`page:560`) now starts above the view's top (by 2.8 pt for 16:9, 26 pt for 4:3, 22 pt for flat, at padding 82). An overlay entry or dialog that the child puts at its own top edge, outside its `SafeArea`, is clipped or under the strip. | Before, at padding 82 the child started at 0 and its top 79 pt (16:9) were under the strip already, so the change is at most `padding - pictureTop`. The canvas and all content inside the `SafeArea` are not affected. The device check after the install (captain, `docs/DUO.md`) looks at the mobile actions overlay and one dialog with the bar shown. |
| Hit testing of the part above `y = 0` | No pointer can be there: it is outside the view, and `RenderBox.hitTest` rejects a position outside the `Stack`. The visible inset (0 to `pictureTop`) is under the opaque strip backing. |
| The backing takes taps that reached the canvas before (right 221 pt with the bar shown) | This is R4. Those taps mapped to a canvas `y` below 0. |
| The backing also shows without `above` (design choice in E3) | Flagged for the captain. To keep strictly to "strip box only", use the old condition on the `Positioned`; no test in this plan depends on the difference. |
| `_updateRect` with a negative offset has no unit test | It is one subtraction that stays child-local for each sign. Device check: with the keyboard and the key-help bar shown, a tap just above the bar goes to the right remote row. |
| The canvas grows by 2.8 pt (16:9) with the bar shown, so the picture scale changes by 0.75 % against today | This is the fix: the scale now is the same in both bar states. The fit area did not depend on the padding, so auto-fit does not start again. |
| With the keyboard shown, `h` in `getSize` can be below the cap | `min(h, ...)` stays; that path does not change. |
| `Stack` clipping is a default, not written in the code | The comment line in E3 names it; `pictureStays` cannot see paint, so the comment guards a later `Clip.none` edit. |
| Float results are not exact | `closeTo` for top and bottom; see the T2 note. |
| The spec's R4 and D2 still say "160 pt"; R6 sets 221 | The plan follows R6 (the later text). The tap at x = 600 is inside both reserves. |
| The 448 pt start of the items is a worst case from one screenshot plus 24 pt for a cellular icon; iOS gives no frames | One named constant. With more items than that, an item can cover Hold Quit again; the device check after the install is the captain's. |
| At 448 the slots are 52.5 pt (72 without the bar), so the buttons move and the labels can scale down (`FittedBox`) | This is the squeeze of R6; each slot stays above the 36 pt the tests ask for. The status line gets 420 pt and ends with an ellipsis sooner. |
| The row needs 416 pt and gets 420: a later change of the reserve or of the 420 can drop the row to 5 buttons | The D2a test and the eight-button test fail then. |
| The real bar height is one measurement (82 pt) | No code uses 82; the tests use 60 and 82, and the arithmetic holds for each padding. |

## Out of plan

`docs/DUO.md` (captain, after the install), `model.dart`, `input_model.dart`,
`remote_page.dart`, `duo_shortcuts.dart`, `duo_status_strip_test.dart` (no value changes), the
fit area, the status-bar policy of the page.

## Captain rulings (2026-12-03, after plan review)

| # | Open question | Ruling |
| --- | --- | --- |
| 1 | Black backing scope | in every strip layout (`pictureTop > 0`), also without `above` or with a strip below 24 pt |
| 2 | `duoCanvasHeight(900, 500, view)` on the crease 0 → 399.5 | approved (follows R2); the cover-screen line with result 0 keeps the clamp covered |
| 3 | "Exactly" for the picture rect | left/right exact; top/bottom `closeTo(…, 0.001)` for float results |
| 4 | `_updateRect` without a unit test | approved; R3 rests on the code reading and the device check |
| 5 | Stale 160 pt in spec R4/D2 | spec text changed to the R6 reserve (221 pt) |
