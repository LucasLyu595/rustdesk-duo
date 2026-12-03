---
name: duo-strip-ignores-status-bar-plan
description: "Plan for making the Duo's top strip, the split and the auto-fit area independent of the iOS status bar's top padding in the strip layouts, with the strip narrowed by a fixed reserve while the bar shows, and widget tests that change the padding."
metadata:
  node_type: plan
  type: project
  status: stable
  work_unit: duo-strip-ignores-status-bar
  modified: 2026-12-03
generated:
  by: claude/claude-fable-5-2
  session: 36bc1b01-f874-4ba4-ad49-cf63f853ac03
  at: 2026-12-03T04:04:36-08:00
---

# Plan: the strip ignores the status bar

Spec: `docs/dispatch-loop/duo-strip-ignores-status-bar/spec.md` (stable). Base `duo-mode` at
`82da70724`. Paths are relative to the worktree
`/Users/lucas/rustdesk-duo/.dispatch-workspaces/duo-strip-ignores-status-bar`. `split` means
`flutter/lib/mobile/duo/duo_split.dart`, `page` means `flutter/lib/mobile/pages/remote_page.dart`.
Line numbers are those at the base commit.

## Approach

The split becomes a function of the fold geometry, the view size and the peer aspect only. The
top padding stays in three places, all on the picture side: `duoPictureOffset` (the child has its
own `SafeArea`), `duoCanvasHeight` (R4) and the fallback branch of `duoFitAreaFrom` (R3). The
strip is drawn from the body's top with the height `pictureTop`. Its right edge moves in by
`kDuoStatusBarItemsReserve` (160) while `padding.top > 0` (R2a); that is a paint-side change in
`build` only, so the split and `onFoldChanged` do not see it. No other file needs a change:
`flutter/lib/models/model.dart:2373` and `flutter/lib/mobile/duo/duo_resolution.dart:134,142`
call functions that keep their `paddingTop` parameter, and `page:598,624` and
`flutter/test/duo_deck_test.dart:77` call `currentDuoSplit` without it.

## Edits in `flutter/lib/mobile/duo/duo_split.dart`

### E1. `duoSplitFrom` (`split:75-98`): no `paddingTop`, fixed tops

Old:

```dart
DuoSplit? duoSplitFrom(DuoGeometry? geometry, Size viewSize,
    {required bool isDuo, double paddingTop = 0, double? aspect, Rect? held}) {
  if (!isDuo || viewSize.width >= viewSize.height) return null;
  final band = _usableBand(geometry, viewSize);
  final full = aspect == null ? null : paddingTop + viewSize.width / aspect;
  final laptop = geometry != null && laptopFoldFrom(geometry) != null;
  ...
  if (crease != null) {
    final strip = paddingTop + kDuoShortcutMinExtent;
  ...
  if (geometry?.screen == DuoScreen.inner && !laptop && full != null) {
    final top = paddingTop + kDuoTopClear;
    final y = min(top + viewSize.width / aspect!,
        kDuoFlatPictureFraction * viewSize.height);
    return DuoSplit(pictureBottom: y, deckTop: y, pictureTop: top);
  }
```

New (the lines not shown do not change):

```dart
DuoSplit? duoSplitFrom(DuoGeometry? geometry, Size viewSize,
    {required bool isDuo, double? aspect, Rect? held}) {
  if (!isDuo || viewSize.width >= viewSize.height) return null;
  final band = _usableBand(geometry, viewSize);
  final laptop = geometry != null && laptopFoldFrom(geometry) != null;
  ...
  if (crease != null) {
    const strip = kDuoShortcutMinExtent;
  ...
  if (geometry?.screen == DuoScreen.inner && !laptop && aspect != null) {
    final y = min(kDuoTopClear + viewSize.width / aspect,
        kDuoFlatPictureFraction * viewSize.height);
    return DuoSplit(pictureBottom: y, deckTop: y, pictureTop: kDuoTopClear);
  }
```

Change the doc comment of `DuoSplit.pictureTop` (`split:25-26`) to: "Where the picture starts,
from the view's top, when it sits below a top strip; 0 without a strip. It does not depend on the
top padding."

Add after `kDuoTopClear` (`split:53`):

```dart
/// The width kept free at the strip's right end while the status bar shows:
/// iOS draws the bar's items there, and gives no frame for them.
const double kDuoStatusBarItemsReserve = 160;
```

### E2. `currentDuoSplit` (`split:125-131`)

```dart
DuoSplit? currentDuoSplit(Size viewSize, {double? aspect}) =>
    duoSplitFrom(DuoFold.instance.geometry.value, viewSize,
        isDuo: DuoFold.instance.isDuo,
        aspect: aspect,
        held: _heldBand(viewSize));
```

### E3. `duoFitAreaFrom` (`split:134-145`): `paddingTop` for the fallback only

```dart
/// The picture area auto-fit aims at; it does not depend on the peer's picture,
/// and in the strip layouts not on the top padding.
Size? duoFitAreaFrom(DuoGeometry? geometry, Size viewSize,
    {required bool isDuo, double paddingTop = 0, Rect? held}) {
  final split = duoSplitFrom(geometry, viewSize, isDuo: isDuo, held: held);
  if (split == null) return null;
  if (held == null && _flatWithoutBand(geometry, viewSize)) {
    return Size(viewSize.width,
        kDuoFlatPictureFraction * viewSize.height - kDuoTopClear);
  }
  if (split.rowBand != null) {
    return Size(viewSize.width, split.pictureBottom - split.pictureTop);
  }
  return Size(viewSize.width, split.pictureBottom - paddingTop);
}
```

The last line equals today's result in the fallback branches: there `pictureTop` is 0, so
`max(pictureTop, paddingTop)` is `paddingTop`. `currentDuoFitArea` (`split:166-170`) does not
change.

### E4. `_DuoSplitBodyState` (`split:213-214, 267-269, 299-317`)

`_current`:

```dart
  DuoSplit? _current() =>
      currentDuoSplit(_view!, aspect: widget.aspect?.call());
```

`_top` and its read in `didChangeDependencies` stay: `build` needs it for the child's offset.

`_log` gets the strip height as a third argument and uses it for `strip` and `buttons`. The
printed line keeps its fields and gains `bar=` after `buttons=`; `offset=` is still the child's
offset. The branch key includes the bar state, so a bar change prints one line.

```dart
  void _log(DuoSplit? split, double top, double stripHeight) {
    final strip = widget.above != null && stripHeight >= kDuoStripMinExtent;
    final buttons = strip && stripHeight >= kDuoShortcutMinExtent;
    final bar = _top > 0 ? 'shown' : 'hidden';
    ...
    final branch = '$layout $strip $buttons $bar';
    ...
    debugPrint('DuoSplit: layout=$layout strip=$strip buttons=$buttons '
        'bar=$bar offset=${n(top)} pad=${n(_top)} '
```

`build`: the child's `Positioned` does not change (`top: top`, same height formula). Old strip
block:

```dart
        final top = duoPictureOffset(split, _top);
        _log(split, top);
        ...
          if (widget.above != null && top >= kDuoStripMinExtent)
            Positioned(
                top: _top,
                left: 0,
                right: 0,
                height: top,
                child: widget.above!),
```

New:

```dart
        final top = duoPictureOffset(split, _top);
        final stripHeight = split?.pictureTop ?? 0.0;
        _log(split, top, stripHeight);
        ...
          if (widget.above != null && stripHeight >= kDuoStripMinExtent)
            Positioned(
                top: 0,
                left: 0,
                right: _top > 0 ? kDuoStatusBarItemsReserve : 0,
                height: stripHeight,
                child: widget.above!),
```

`_top` changes through `didChangeDependencies` (it reads `MediaQuery.paddingOf`), which
rebuilds the body; `onFoldChanged` is called only when the split changes, and it does not.

### E5. `duoCanvasHeight` (`split:342-349`)

Only the call changes: `final split = currentDuoSplit(viewSize, aspect: aspect);`. The return
line keeps `max(split.pictureTop, paddingTop)` (R4). The signature does not change, so
`model.dart` is not touched.

## Edit in `flutter/lib/mobile/pages/remote_page.dart` (`_updateRect`, `page:1135-1139`)

```dart
      final dy = duoPictureOffset(
          currentDuoSplit(media.size, aspect: duoPeerAspect(gFFI.ffiModel.pi)),
          media.padding.top);
```

Run `dart format` on the two source files and the two test files only.

## Test edits

Numbers for the view 669 x 951 with the band top at 455.5:

| Case | Arithmetic | `pictureTop` | `pictureBottom` |
| --- | --- | --- | --- |
| Crease 16:9 | 669 / (16/9) = 376.3125; 455.5 - 376.3125 = 79.1875; max(56, 79.1875) | 79.1875 | 455.5 |
| Crease 4:3 | 669 / (4/3) = 501.75; 455.5 - 501.75 = -46.25; max(56, -46.25) | 56 | 455.5 |
| Crease, no aspect | fitted = strip = 56 | 56 | 455.5 |
| Flat 4:3 | 60 + 501.75 = 561.75; 0.6 x 951 = 570.6; min | 60 | 561.75 |

Squeezed strip width: 669 - 160 = 509. Its button row: 509 - 2 x 40 = 429, and
8 x `kDuoShortcutSlotMin` = 416, so eight buttons fit. Fit area: crease 455.5 - 56 = 399.5; flat 570.6 - 60 = 510.6; cover fallback with padding 60:
0.45 x 678 - 60 = 245.1.

### T1. `flutter/test/duo_split_test.dart`, existing expectations that change

| Test | Old | New | Why |
| --- | --- | --- | --- |
| `a top padding of 60: the strip still shows` (line 294) | strip `Rect.fromLTWH(0, 60, 669, 56)` | strip top 0, left 0, width 509 (669 - 160), height `closeTo(79.1875, 0.001)`; child top `closeTo(19.1875, 0.001)` (79.1875 - 60), child bottom 455.5. New title: `a top padding of 60: the strip stays at the top` | R1, R2, R2a, R4 |
| `duoCanvasHeight caps the height above the split only`, `duoCanvasHeight(900, 50, view)` after `_geo()` (line 409) | 349.5 (455.5 - 106) | 399.5 (455.5 - max(56, 50)) | R1 |
| Same test, new line after line 411 | none | `duoCanvasHeight(900, 100, view, aspect: 16 / 9)` is `closeTo(355.5, 0.01)` (455.5 - max(79.1875, 100)) | R4 |

All other lines of that test keep their values: 900; 501.75 (561.75 - 60); 376.31
(455.5 - 79.1875); 300; 0 (455.5 - 500 is below 0); 255.1 (305.1 - 50); 900. No other test in
the three files passes a padding, so no other expectation changes.

### T2. New D1 test, in the group `the strip always shows`, after the padding-60 test

`_setView` already registers `tester.view.reset`, which also resets the padding;
`addTearDown(tester.view.resetPadding)` is added so the test does not depend on that. The device
pixel ratio is 1, so `FakeViewPadding(top: 60)` is 60 logical points.

```dart
    void staysUnderTheStatusBar(String name, DuoGeometry Function() geometry,
        double aspect, double stripHeight, double bottom, double fitHeight) {
      testWidgets('$name: a status bar does not move the strip or the fit area',
          (tester) async {
        const view = Size(669, 951);
        _setView(tester, view);
        addTearDown(tester.view.resetPadding);
        var changes = 0;
        DuoFold.instance.update(geometry());
        await tester
            .pumpWidget(body(aspect: aspect, onFoldChanged: () => changes++));
        final strip = tester.getRect(find.byKey(aboveKey));
        final below = tester.getRect(find.byKey(belowKey));
        final area = currentDuoFitArea(view)!;
        expect(strip.topLeft, Offset.zero);
        expect(strip.width, 669);
        expect(strip.height, closeTo(stripHeight, 0.001));
        expect(tester.getRect(find.byKey(childKey)).top,
            closeTo(stripHeight, 0.001));
        expect(tester.getRect(find.byKey(childKey)).bottom,
            closeTo(bottom, 0.001));
        expect(area.width, 669);
        expect(area.height, closeTo(fitHeight, 0.01));

        tester.view.padding = const FakeViewPadding(top: 60);
        await tester.pump();
        await tester.pump();
        final child = find.byKey(childKey);
        expect(MediaQuery.paddingOf(tester.element(child)).top, 60);
        expect(tester.getRect(find.byKey(aboveKey)),
            Rect.fromLTWH(0, 0, 509, strip.height));
        expect(tester.getRect(find.byKey(belowKey)), below);
        expect(tester.getRect(child).bottom, closeTo(bottom, 0.001));
        expect(tester.getRect(child).top,
            closeTo(stripHeight > 60 ? stripHeight - 60 : 0, 0.001));
        expect(currentDuoFitArea(view, paddingTop: 60), area);
        expect(changes, 0);

        tester.view.resetPadding();
        await tester.pump();
        await tester.pump();
        expect(MediaQuery.paddingOf(tester.element(child)).top, 0);
        expect(tester.getRect(find.byKey(aboveKey)), strip);
        expect(tester.getRect(find.byKey(belowKey)), below);
        expect(tester.getRect(child).top, closeTo(stripHeight, 0.001));
        expect(tester.getRect(child).bottom, closeTo(bottom, 0.001));
        expect(currentDuoFitArea(view), area);
        expect(changes, 0);
      });
    }

    staysUnderTheStatusBar('crease 16:9', _geo, 16 / 9, 79.1875, 455.5, 399.5);
    staysUnderTheStatusBar('crease 4:3', _geo, 4 / 3, 56, 455.5, 399.5);
    staysUnderTheStatusBar('flat', _flat, 4 / 3, 60, 561.75, 510.6);
```

The `MediaQuery.paddingOf` checks prove that the padding reached the body, so the test cannot
pass for the wrong reason. The strip is 669 wide at padding 0 (`strip.width`), 509 at 60 and
669 again after the reset (`strip` compared whole). At the base commit each case fails at the
first strip-rect check after the padding change (the strip moves to `y = 60` and stays 669
wide) and the fit area and `changes` checks would fail too (crease `pictureTop` becomes 116,
flat 120).

### T2a. New tests in the same group, after T2

The squeezed strip keeps its eight buttons (D1, second test). The sender stub is the one in
`flutter/test/duo_status_strip_test.dart:38-62`. Add the imports
`package:flutter_hbb/mobile/duo/duo_shortcuts.dart` and
`package:flutter_hbb/mobile/duo/duo_status_strip.dart` to `duo_split_test.dart`. The last pump
disposes the strip's timer, as the existing strip tests do.

```dart
    testWidgets('the squeezed strip keeps its eight buttons', (tester) async {
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 509,
            height: 79,
            child: DuoStatusStrip(
              now: () => DateTime(2026, 11, 22, 9, 5),
              send: (name,
                  {required alt,
                  required ctrl,
                  required shift,
                  required command}) {},
            ),
          ),
        ),
      ));
      expect(kDuoShortcuts.length, 8);
      for (final s in kDuoShortcuts) {
        final r = tester.getRect(find.byKey(Key('duo-shortcut-${s.id}')));
        expect(r.width, greaterThanOrEqualTo(36), reason: s.id);
        expect(r.left, greaterThanOrEqualTo(40), reason: s.id);
        expect(r.right, lessThanOrEqualTo(469), reason: s.id);
      }
      expect(find.text('09:05'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a status bar change prints one line', (tester) async {
      _setView(tester, const Size(669, 951));
      addTearDown(tester.view.resetPadding);
      final lines = <String>[];
      final saved = debugPrint;
      debugPrint = (String? m, {int? wrapWidth}) => lines.add(m ?? '');
      try {
        DuoFold.instance.update(_geo());
        await tester.pumpWidget(body(aspect: 16 / 9));
        tester.view.padding = const FakeViewPadding(top: 60);
        await tester.pump();
        await tester.pump();
        tester.view.resetPadding();
        await tester.pump();
        final all = lines.where((l) => l.startsWith('DuoSplit:')).toList();
        expect(all, hasLength(3));
        expect(all[0], contains('layout=crease strip=true buttons=true bar=hidden'));
        expect(all[1], contains('layout=crease strip=true buttons=true bar=shown'));
        expect(all[2], contains('bar=hidden'));
      } finally {
        debugPrint = saved;
      }
    });
```

The existing `a branch change prints one line` test keeps its expectations: `bar=` comes after
`buttons=`, so `layout=crease strip=true` and `layout=none` still match and the counts hold (the
padding does not change in it). Run `dart format`, which wraps the two long `contains` lines.

### T3. New test in `flutter/test/duo_resolution_test.dart`, after the fit-area test (line 277)

`test('a top padding does not change the fit area in the strip layouts', ...)`, view 669 x 951,
band `Rect.fromLTWH(0, 455.5, 669, 40)`. Geometries (all `const DuoGeometry`): `crease` = book,
inner, the band, angle 90; `flat` = open, inner, no hinge, angle 180; `lost` = open, unknown, no
hinge, no angle. Each `duoFitAreaFrom(..., isDuo: true, paddingTop: pad)`:

| Geometry, view | `pad` | `held` | Expect |
| --- | --- | --- | --- |
| `crease`, view | 0, 60, 100 (loop) | none | `const Size(669, 399.5)` |
| `lost`, view | 0, 60, 100 (loop) | the band | `const Size(669, 399.5)` |
| `flat`, view | 0, 60, 100 (loop) | none | height `closeTo(510.6, 0.01)` |
| `null`, `Size(466, 678)` (fallback keeps the padding) | 60 | none | height `closeTo(245.1, 0.01)` |
| `lost`, view (fallback keeps the padding) | 60 | none | height `closeTo(367.95, 0.01)` (0.45 x 951 - 60) |

## Gates

Run on the MBP in the worktree. Never stage `flutter/ios/Runner.xcodeproj/project.pbxproj`.

1. Focused: `cd flutter && flutter test test/duo_split_test.dart test/duo_resolution_test.dart test/duo_deck_test.dart test/duo_status_strip_test.dart`
2. Analyze: `cd flutter && flutter analyze lib/mobile/duo lib/mobile/pages/remote_page.dart test/duo_split_test.dart test/duo_resolution_test.dart`
   must give no new issue against the base (record the base count first if it is not zero).
3. Red check (D2), with the edits not yet committed:
   `git stash push flutter/lib/mobile/duo/duo_split.dart`, then
   `cd flutter && flutter test test/duo_split_test.dart --plain-name 'a status bar does not move'`
   must fail in all three cases, then `git stash pop` and gate 1 again must pass. The
   failure must be an assertion failure, not a compile error: for that reason no test names
   `kDuoStatusBarItemsReserve` (the tests use 509 and 469). The eight-button test passes on the
   old code too; it guards the strip widget at the squeezed width. Record the
   failing output in `results.md`. The page edit compiles against the old `split` because the old
   `paddingTop` has a default.
4. Closing (D3): `cd flutter && flutter test test/duo_*_test.dart` and gate 2 again.

This unit touches nothing under `scripts/tests/`, so the kernel's scratch-git and selftest
lints do not apply.

## Requirement to test map

| Req | Test |
| --- | --- |
| R1 | T2 (strip rect, deck rect, picture bottom equal at padding 0, 60, 0); T1 `duoCanvasHeight` 399.5; the compiler (no `paddingTop` parameter on `duoSplitFrom` / `currentDuoSplit`) |
| R2a | T2 (strip width 669, 509, 669; `changes` 0; deck rect and fit area equal); T2a eight buttons in 509 x 79, all between x = 40 and 469; T2a `bar=shown` line |
| R2 | T2 crease 4:3 and flat (child offset 0 at padding 60, strip still there with height `pictureTop`); T1 padding-60 test |
| R3 | T3 (crease, held crease, flat, both fallbacks); T2 `currentDuoFitArea(view, paddingTop: 60)` |
| R4 | T2 child top (`pictureTop` at padding 0, `max(0, pictureTop - 60)` at 60); T1 `duoCanvasHeight(900, 100, ...)` = 355.5 and the unchanged padding-0 values |
| R5 | T2a log test (`bar=`, one line per bar change); the unchanged tests: landscape and non-Duo, cover fallback, held crease, rotation, `a branch change prints one line`, `duo_deck_test.dart` |
| D1 | T2 (first test); T2a eight buttons (second test) |
| D2 | T1; gate 3 |
| D3 | Gates 2 and 4 |

## Risks

| Risk | Handling |
| --- | --- |
| A caller outside the owned files still passes `paddingTop` to the split | Checked by grep at the base: only `page:1137`, `split:214` and `split:345` do. Gate 2 covers `lib/mobile/duo` and the page; the test build compiles `model.dart`. |
| The reserve of 160 comes from one screenshot; iOS gives no item frames | Accepted by the spec ("What Flutter can see"). It is one named constant; the device check after install is the captain's. Items on the bar's left are out of scope. |
| The squeezed strip's content is centred in 509 pt, so the buttons move about 80 pt left when the bar appears | This is the squeeze of R2a; the strip's top and height do not move. |
| The eight-button test is in `duo_split_test.dart`, not in `duo_status_strip_test.dart` where the `pump` helper is | The spec's owned files do not list `duo_status_strip_test.dart`. See the open question. |
| Crease 4:3 with a shown bar: the picture starts at 60 and not at 56, so the canvas is 4 pt shorter than the fit area | This is R4. Auto-fit does not start again, because the fit area does not change. |
| The body's top is not the view's top on some route | `DuoSplitBody` sits in the page body without an app bar or outer `SafeArea` (the earlier unit's check); `pictureTop` was already measured from the view's top. The device check after install is the captain's (`docs/DUO.md`). |
| `tester.view.padding` does not reach `MediaQuery` in the test | The two `MediaQuery.paddingOf` assertions in T2 make that a failure, not a silent pass. |
| Float results (669 / (16/9)) are not exact | New expectations use `closeTo`; before/after comparisons use the same computed rects. |

## Out of plan

`docs/DUO.md` (captain, after the install), `model.dart`, `duo_resolution.dart`, the status-bar
policy of the page.
