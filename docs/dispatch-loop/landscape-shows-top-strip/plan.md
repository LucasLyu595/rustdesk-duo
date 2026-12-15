---
name: landscape-shows-top-strip-plan
description: "Plan for showing the Duo status strip above the picture in landscape when the fitted picture leaves 56 pt above it, with a canvas that leaves out the strip and an equal band at the bottom so the picture does not move, and for a 48 pt bottom bar on the Duo in landscape."
metadata:
  node_type: plan
  type: project
  status: approved
  work_unit: landscape-shows-top-strip
  modified: 2026-12-14
generated:
  by: claude/claude-fable-5-2
  session: 95a41f32-298e-442d-bccb-b7170e07bea7
  at: 2026-12-14T18:00:08-08:00
---

# Plan: landscape shows the top strip, with a shorter bottom bar

Spec: `docs/dispatch-loop/landscape-shows-top-strip/spec.md` (approved). Base `duo-mode` at
`ba404fedb`. Paths are relative to the worktree
`/Users/lucas/rustdesk-duo/.dispatch-workspaces/landscape-shows-top-strip` on the MBP (`ssh mbp`).
`split` means `flutter/lib/mobile/duo/duo_split.dart`, `fold` means
`flutter/lib/mobile/duo/duo_fold.dart`, `page` means `flutter/lib/mobile/pages/remote_page.dart`,
`model` means `flutter/lib/models/model.dart`, `land` means the new file
`flutter/lib/mobile/duo/duo_landscape.dart`. Line numbers are those at the base commit.

Never touch or stage `flutter/ios/Runner.xcodeproj/project.pbxproj`.

## What the code does today (measured)

Measured on `s9.png` and `L1.png` (951x669 pt, 16:9 peer, keyboard hidden), by pixel scan:

| Fact | Value | Cause in the code |
| --- | --- | --- |
| Picture | x 0 to 866, y 90.5 to 578 (866 x 487) | `model:2340-2377` (`getSize`): in landscape the canvas height is the full view height 669 (no top padding, no bottom bar subtracted, `model:2355-2372`); the width is `951 - padding.left - padding.right = 866`. The adaptive scale (`model:2168-2178`) is `866/1920`, so the picture is 487 pt tall and is centred in 669: `(669 - 487) / 2 = 91` |
| Grey band above the picture | y 0 to 90, colour (33,33,33) | the centring above, not a safe-area offset; top padding is 0 |
| Grey gap below the picture | y 578 to 587 (9 pt) | the same centring; the bar covers the rest |
| Right column | x 866 to 951 (85 pt) | `padding.right = 85`: iOS draws the status items there in landscape. The child's `SafeArea` (`page:567`) keeps the picture out of it |
| Bottom bar | y 587 to 669 (82 pt), icons centred at y 611 | the theme is Material 2 (`flutter/lib/common.dart:374,473`, `useMaterial3: false`), so `BottomAppBar` has no fixed height: the row of `IconButton`s is 48 pt, and the bar's own `SafeArea` (Flutter `bottom_app_bar.dart:230`) adds the bottom inset of 34 pt. `48 + 34 = 82` |

Two results follow:

1. The picture is centred in the view. A strip of 56 pt fits in the band above it and the
   picture does not have to move: the picture top is at 91, the strip ends at 56.
2. The bar's content is already 48 pt. The extra 34 pt is the bottom safe-area inset. R4 as
   written ("at most 48 pt content height, excluding any bottom safe-area inset") is true at
   the base commit, so a change that keeps the inset gives Lucas nothing. See fork F1.

## Approach

1. **Decision (pure, new file `land`).** `duoLandscapeFrom` returns a `DuoLandscape`
   (`pictureTop`, `pictureBottom`) or null. It never returns a `DuoSplit`, and `duoSplitFrom`
   and `currentDuoSplit` (`split:81-108`, `split:132-136`) are not edited, so they stay null in
   landscape and `_duoDeckActive` (`page:597-598`) stays false.
2. **Symmetric canvas.** `pictureTop = 56` (`kDuoShortcutMinExtent`) and
   `pictureBottom = viewHeight - max(56, kDuoLandscapeBarExtent) = viewHeight - 56`. The canvas
   is `viewHeight - 112` tall and has the same centre as today's canvas, so a picture that
   fits keeps its size and its place (16:9 on the device: y 91 to 578 before and after). The
   canvas leaves out the strip (R2) and ends above the 48 pt bar (621).
3. **Fits test (R1).** `pictureHeight = (viewWidth - padding.left - padding.right) / aspect`.
   The strip shows when `pictureHeight <= pictureBottom - pictureTop + 0.01`. The bottom
   reserve covers the bar (48 <= 56), so the bar's height is in the test, and the result does
   not change when the user hides the bar.
4. **Body.** `DuoSplitBody` gets an opt-in `landscapeStrip` flag (default false). With a
   `DuoLandscape` it places the child at `pictureTop - padding.top` (the same rule as
   `duoPictureOffset`, `split:114-115`), down to the body's bottom, and the strip on top of
   it at y 0 to 56, from `padding.left` to `viewWidth - padding.right`. No deck is built.
5. **Canvas.** `duoCanvasHeight` (`split:364-370`) gets the landscape branch. `getSize`
   (`model:2373-2374`) passes the view padding.
6. **Bar.** A new widget `DuoLandscapeBar` in `land` builds the same `BottomAppBar` with
   `height: 48` and without the bottom inset. `getBottomAppBar` (`page:704-801`) uses it on
   a Duo's inner screen in landscape.
7. **Opt-in gate.** The existing tests `rotation to landscape and back keeps the strip`
   (`flutter/test/duo_split_test.dart:600-618`) and `a branch change prints one line`
   (`:638-659`) expect no strip and `layout=none` from a plain `DuoSplitBody` in landscape,
   and D4 says they pass unmodified. Also `getSize` serves the camera page
   (`view_camera_page.dart`), which has no strip. So the landscape layout is on only while a
   `DuoSplitBody(landscapeStrip: true)` is mounted. The body counts itself in `DuoFold`;
   `currentDuoLandscape` reads that count. Only the remote page sets the flag.

Callers that need no edit:

| Caller | Why |
| --- | --- |
| `page:495-499` (`_bottomWidget`), `page:506`, `page:597-606` | use `_duoDeckActive`, which stays false in landscape |
| `flutter/lib/models/input_model.dart:1937-1947` | subtracts `padding.left` and `padding.top` from the child-local position; the canvas stays at child-local `padding.top` |
| `model:2380-2384` (`getAdjustY`) | child-local, as in portrait |
| `flutter/lib/mobile/duo/duo_resolution.dart:151-164` | `currentDuoFitArea` stays null in landscape: no auto-fit in landscape, as today. The landscape strip never changes the Mac mode |
| `flutter/lib/mobile/duo/duo_status_strip.dart` | the strip widget takes its width from its box; 866 pt and 730 pt hold eight buttons (`_sidePadding`, `:48`) |
| `page:1045` (`getGestureHelp`) | out of scope; the gesture-help bar keeps its size |

## Edits

### E1. New file `flutter/lib/mobile/duo/duo_landscape.dart`

Imports: `dart:math`, `package:duo_display/duo_display.dart`, `package:flutter/material.dart`,
`duo_fold.dart`, `duo_shortcuts.dart show kDuoShortcutMinExtent`. It must not import
`duo_split.dart` (no import cycle).

```dart
/// The bottom bar's height on a Duo in landscape.
const double kDuoLandscapeBarExtent = 48;

/// Rounding room in the fits test.
const double kDuoLandscapeFitSlack = 0.01;

/// The picture area below the landscape strip, from the view's top.
@immutable
class DuoLandscape {
  const DuoLandscape({required this.pictureTop, required this.pictureBottom});
  final double pictureTop;
  final double pictureBottom;
  // operator == and hashCode over both fields
}

/// True on a Duo's inner screen with a view wider than tall.
bool duoLandscapeViewFrom(DuoGeometry? geometry, Size viewSize,
        {required bool isDuo}) =>
    isDuo &&
    viewSize.width > viewSize.height &&
    geometry?.screen == DuoScreen.inner;

/// The landscape strip layout, or null: not a Duo's inner screen in landscape,
/// an unknown aspect, or a picture that would shrink below the strip.
DuoLandscape? duoLandscapeFrom(DuoGeometry? geometry, Size viewSize,
    {required bool isDuo,
    double? aspect,
    EdgeInsets padding = EdgeInsets.zero}) {
  if (!duoLandscapeViewFrom(geometry, viewSize, isDuo: isDuo)) return null;
  if (aspect == null || aspect <= 0) return null;
  const top = kDuoShortcutMinExtent;
  final bottom =
      viewSize.height - max(kDuoShortcutMinExtent, kDuoLandscapeBarExtent);
  final width = viewSize.width - padding.left - padding.right;
  if (width <= 0 || width / aspect > bottom - top + kDuoLandscapeFitSlack) {
    return null;
  }
  return DuoLandscape(pictureTop: top, pictureBottom: bottom);
}

/// The strip's left and right insets: clear of the side safe areas, and of the
/// status bar's items when the bar shows at the top ([reserve], from the
/// view's right edge).
EdgeInsets duoLandscapeStripInsets(EdgeInsets padding,
        {required double reserve}) =>
    EdgeInsets.only(
        left: padding.left,
        right: max(padding.right, padding.top > 0 ? reserve : 0));

bool currentDuoLandscapeView(Size viewSize) => duoLandscapeViewFrom(
    DuoFold.instance.geometry.value, viewSize,
    isDuo: DuoFold.instance.isDuo);

/// Null unless a body with the landscape strip is mounted.
DuoLandscape? currentDuoLandscape(Size viewSize,
        {double? aspect, EdgeInsets padding = EdgeInsets.zero}) =>
    DuoFold.instance.landscapeStrip
        ? duoLandscapeFrom(DuoFold.instance.geometry.value, viewSize,
            isDuo: DuoFold.instance.isDuo, aspect: aspect, padding: padding)
        : null;

/// The bottom bar on a Duo in landscape: [kDuoLandscapeBarExtent] tall, with
/// no bottom safe-area inset. The side insets stay.
class DuoLandscapeBar extends StatelessWidget {
  const DuoLandscapeBar({super.key, required this.color, required this.child});
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery.removePadding(
        context: context,
        removeBottom: true,
        child: BottomAppBar(
            elevation: 10,
            color: color,
            height: kDuoLandscapeBarExtent,
            child: child),
      );
}
```

The `IconButton`s are not changed: default tap target 48 x 48, icon 24 (R4: >= 40, >= 24).

### E2. `flutter/lib/mobile/duo/duo_fold.dart`

- After `fold:77-78`: add `int _landscapeStrips = 0;`,
  `bool get landscapeStrip => _landscapeStrips > 0;`,
  `void addLandscapeStrip() => _landscapeStrips++;` and
  `void removeLandscapeStrip() { if (_landscapeStrips > 0) _landscapeStrips--; }`.
  A count, not a bool: a new page's `initState` can run before the old page's `dispose`.
- `reset()` (`fold:121-128`): add `_landscapeStrips = 0;`.

### E3. `flutter/lib/mobile/duo/duo_split.dart`

Add `import 'duo_landscape.dart';` (`split:7-8`).

**E3a. New helper after `duoPictureOffset` (`split:114-115`).** `duoPictureOffset` itself is
unchanged.

```dart
/// [duoPictureOffset] for the current layout, the landscape strip included.
double currentDuoPictureOffset(Size viewSize, EdgeInsets padding,
    {double? aspect}) {
  final land = currentDuoLandscape(viewSize, aspect: aspect, padding: padding);
  if (land != null) return land.pictureTop - padding.top;
  return duoPictureOffset(currentDuoSplit(viewSize, aspect: aspect), padding.top);
}
```

**E3b. Widget (`split:182-208`).** Add `this.landscapeStrip = false` and

```dart
  /// Shows [above] in landscape too, when the picture keeps its size below it.
  final bool landscapeStrip;
```

**E3c. State (`split:214-272`).**

- Fields (`split:215-218`): add `DuoLandscape? _land;` and `EdgeInsets _pad = EdgeInsets.zero;`.
  Keep `_top`; set it from `_pad.top`.
- Add next to `_current()` (`split:220-221`):
  `DuoLandscape? _currentLand() => currentDuoLandscape(_view!, aspect: widget.aspect?.call(), padding: _pad);`
- `initState` (`split:224-228`): `if (widget.landscapeStrip) DuoFold.instance.addLandscapeStrip();`
  before the listeners. `dispose` (`split:240-244`): the matching `removeLandscapeStrip()`.
  `didUpdateWidget` (`split:231-237`): add or remove when `landscapeStrip` changed.
- `didChangeDependencies` (`split:247-260`): `_pad = MediaQuery.paddingOf(context); _top = _pad.top;`
  compute `land = _currentLand()`; `changed = split != _split || land != _land`; store both.
  The post-frame `onFoldChanged` call is unchanged. This is the R7 path: a rotation changes
  `MediaQuery.sizeOf`, the layout changes, `onFoldChanged` runs `updateViewStyle()`
  (`page:609-612`).
- `_onFold` (`split:262-267`): compare and store both; call `onFoldChanged` when either changed.
- `_onAspect` (`split:269-272`): `setState` when either changed. No `onFoldChanged`, as today:
  the notifier is the canvas model, which has just run `getSize` with the new aspect.

**E3d. `_log` (`split:274-298`).** New signature `_log(DuoSplit? split, DuoLandscape? land, double top, double stripHeight)`.
`layout` is `'landscape'` when `widget.landscapeStrip && currentDuoLandscapeView(_view!)`
(with or without `land`); else the old chain. `strip` and `buttons` keep their formulas, so
they are true with `land` and false without. Append ` side=${n(_pad.left)}/${n(_pad.right)}`
at the end of the line. The dedup key `branch` is unchanged in form, so a line prints once per
change (R6): `DuoSplit: layout=landscape strip=true buttons=true bar=hidden ...` or
`DuoSplit: layout=landscape strip=false buttons=false ...`. A body without the flag still
prints `layout=none` in landscape (existing test `:655`).

**E3e. `build` (`split:302-348`).**

```dart
    final split = _split;
    final land = _land;
    ...
        final top =
            land != null ? land.pictureTop - _top : duoPictureOffset(split, _top);
        final stripHeight = land?.pictureTop ?? split?.pictureTop ?? 0.0;
        final insets = land != null
            ? duoLandscapeStripInsets(_pad, reserve: kDuoStatusBarItemsReserve)
            : EdgeInsets.only(right: _top > 0 ? kDuoStatusBarItemsReserve : 0);
        _log(split, land, top, stripHeight);
```

- Child `Positioned` (`split:312-320`): unchanged. With `split == null` its height is
  `height - top`, so in landscape the child runs from `56 - padding.top` to the body's bottom.
- Strip `Positioned` (`split:322-339`): `left: land != null ? _pad.left : 0`,
  `right: land != null ? _pad.right : 0`; the inner `Padding` becomes
  `EdgeInsets.only(right: insets.right - (land != null ? _pad.right : 0))`. In portrait this
  is the old code value for value. In landscape the opaque backing spans from the left inset
  to the picture's right edge and never lies under the status column; with a top bar the
  content ends `kDuoStatusBarItemsReserve` from the view's right edge (R3).
- Deck `Positioned` (`split:340-347`): unchanged (`split == null` in landscape).

**E3f. `duoCanvasHeight` (`split:362-370`).**

```dart
double duoCanvasHeight(double h, double paddingTop, Size viewSize,
    {double? aspect, EdgeInsets padding = EdgeInsets.zero}) {
  final split = currentDuoSplit(viewSize, aspect: aspect);
  if (split == null) {
    final land =
        currentDuoLandscape(viewSize, aspect: aspect, padding: padding);
    if (land == null) return h;
    return max(0, min(h, land.pictureBottom) - land.pictureTop);
  }
  ... // unchanged
}
```

In landscape `h` is `viewHeight - keyboard inset - key-help bottom` (`model:2351-2354`), so with
a keyboard the canvas is the room between the strip and the keyboard.

### E4. `flutter/lib/models/model.dart:2373-2374`

```dart
      h = duoCanvasHeight(h, mediaData.padding.top, size,
          aspect: duoPeerAspect(parent.target?.ffiModel.pi),
          padding: mediaData.padding);
```

No other line in `model.dart` changes. The body reads `MediaQuery.paddingOf` inside the
`Scaffold` body (bottom removed, left, right and top kept); the test uses left, right and top
only, so body and model agree.

### E5. `flutter/lib/mobile/pages/remote_page.dart` (wiring only)

- Import `../duo/duo_landscape.dart` (`page:28-33`).
- `_duoSplit` (`page:608-615`): add `landscapeStrip: true,`.
- `getBottomAppBar` (`page:704-801`): bind the existing outer `Row(...)` (`page:709-799`) to
  `final bar = Row(...)` with no change inside it, then

  ```dart
    return currentDuoLandscapeView(MediaQuery.sizeOf(context))
        ? DuoLandscapeBar(color: MyTheme.accent, child: bar)
        : BottomAppBar(elevation: 10, color: MyTheme.accent, child: bar);
  ```

  Same buttons, same order. Portrait, the cover screen and non-Duo devices take the old branch.
- `_updateRect` (`page:1134-1137`): replace the `duoPictureOffset(currentDuoSplit(...), media.padding.top)`
  call with `currentDuoPictureOffset(media.size, media.padding, aspect: duoPeerAspect(gFFI.ffiModel.pi))`,
  so the key-help rect stays child-local below the landscape strip.

### E6. `docs/DUO.md` (D7)

Add row 24 after row 23 (`docs/DUO.md:36`), same three-column style: what changed (landscape
strip when the picture leaves 56 pt above it; the picture does not move; the bar is 48 pt
with no bottom inset; `duo_landscape.dart`), then "covered by tests; installed/device check
pending".

## Numbers

| Case (view 951x669) | Canvas width | Picture height | Room (613 - 56) | Result | Picture y |
| --- | --- | --- | --- | --- | --- |
| 16:9, padding 0 | 951 | 534.94 | 557 | strip | 67.03 to 601.97 (same as centred in 669) |
| 16:9, right inset 85 (device) | 866 | 487.13 | 557 | strip | 90.94 to 578.06 (as measured today) |
| 4:3, padding 0 | 951 | 713.25 (capped 669) | 557 | no strip | as today |
| 4:3, right inset 85 | 866 | 649.5 | 557 | no strip | as today |
| 951x557 peer, padding 0 | 951 | 557 | 557 | strip (boundary) | 56 to 613 |
| 951x557.5 peer, padding 0 | 951 | 557.5 | 557 | no strip | as today |

Body: 669 - 48 = 621 with the bar, 669 without. The canvas ends at 613 in both.

## Tests: new file `flutter/test/duo_landscape_test.dart`

`tearDown(DuoFold.instance.reset)`. Helpers as in `duo_split_test.dart:9-39` (`_flat()` inner
geometry, `_setView`). `view = Size(951, 669)`. Widget bodies pass `landscapeStrip: true`,
`above: SizedBox.expand(key: aboveKey)`, `below: SizedBox.expand(key: belowKey)` and the child
`SafeArea(child: SizedBox.expand(key: pictureKey))` inside a `Listener`, as `pictureBody`
does (`duo_split_test.dart:287-305`). `pictureRect(canvasHeight, aspect, width)` is a test
helper that applies the adaptive scale of `model:2168-2178` and centres the picture.

| Id | Test name | Asserts | Covers |
| --- | --- | --- | --- |
| L1 | `16:9 fits: the picture area is 56 to 613` | `duoLandscapeFrom(_flat(), view, isDuo: true, aspect: 16/9)` equals `DuoLandscape(pictureTop: 56, pictureBottom: 613)`; the same with `padding: EdgeInsets.only(right: 85)` | R1, D1 |
| L2 | `4:3 does not fit` | null for 1024/768, with and without the right inset | R1, D2 |
| L3 | `the boundary aspect fits and a taller picture does not` | aspect `951/557` gives a layout; `951/557.5` gives null; with right inset 85, `866/557` fits and `866/557.5` does not | D5 |
| L4 | `portrait, the cover screen, a non-Duo and an unknown aspect give none` | null for `Size(669, 951)`; for `screen: DuoScreen.outer` on `Size(678, 466)`; for `isDuo: false`; for `aspect: null`; `duoLandscapeViewFrom` true only for the inner landscape view | R5 |
| L5 | `strip insets: side safe areas, and the reserve under a top bar` | `duoLandscapeStripInsets`: right 85 gives `(left 0, right 85)`; top 20 gives right 221; top 20 and right 85 gives 221; left 59 gives left 59 | R3 |
| L6 | `the split and the deck stay off in landscape` | with `_flat()` and with a mounted flagged body: `currentDuoSplit(view, aspect: 16/9)` is null (the expression of `_duoDeckActive`, `page:597-598`), `currentDuoFitArea(view)` is null, `find.byKey(belowKey)` finds nothing | R5, D4 |
| L7 | `without a flagged body landscape is as before` | no body mounted: `currentDuoLandscape` null and `duoCanvasHeight(669, 0, view, aspect: 16/9) == 669`; after a flagged body is pumped and then replaced by `SizedBox()`, null again | R5, gate E2 |
| W1 | `16:9: the strip is at the top and the picture keeps its rect` | padding 0: `aboveKey` rect `Rect.fromLTWH(0, 0, 951, 56)`; `pictureKey` top 56, bottom 669; `duoCanvasHeight(669, 0, view, aspect: 16/9) == 557`; `pictureRect(557, ...)` shifted by 56 equals `pictureRect(669, ...)` (same size, same place); its top >= 56 | R1, R2, D1 |
| W2 | `4:3: no strip, the child fills the body` | `aboveKey` finds nothing; child rect `Rect.fromLTWH(0, 0, 951, 669)`; `duoCanvasHeight(669, 0, view, aspect: 4/3) == 669` | D2 |
| W3 | `a top padding of 20: the strip stays at the top and ends at the reserve` | `FakeViewPadding(top: 20)`: `aboveKey` top 0, left 0, right `951 - kDuoStatusBarItemsReserve` (730), height 56; `pictureKey` top 56; canvas height 557 | R3, D3 |
| W4 | `a right inset of 85: the strip ends at the picture's right edge` | `FakeViewPadding(right: 85)`: `aboveKey` rect `Rect.fromLTWH(0, 0, 866, 56)`; `pictureKey` right 866; `FakeViewPadding(left: 59)`: `aboveKey` left 59 | R3 |
| W5 | `a tap on the strip does not reach the picture` | tap at (400, 30) and, with top padding 20, at (900 - 85, 30) in the reserve: the child's `onPointerDown` count stays 0; a tap at (400, 300) counts 1 | R2 |
| W6 | `rotation switches between the crease layout and the landscape strip` | 669x951 with the crease geometry: strip and deck (`belowKey` top 455.5). Rotate to 951x669 with `_flat()`: strip rect `0,0,951,56`, no `belowKey`, `onFoldChanged` called, canvas height 557. Rotate back: `belowKey` top 455.5, strip present, `currentDuoLandscape` null, `duoCanvasHeight(900, 0, Size(669, 951), aspect: 16/9)` is `closeTo(376.31, 0.01)` | R7 |
| W7 | `a changed aspect adds and removes the strip` | a `ValueNotifier` as `aspectChanged`: 16:9 to 4:3 removes `aboveKey`; back to 16:9 restores it | R1, R7 |
| W8 | `the landscape layout prints one line per change` | capture `debugPrint` as `duo_split_test.dart:638-659`: mount 16:9 gives one line containing `layout=landscape strip=true buttons=true`; a rebuild adds none; 4:3 adds one containing `layout=landscape strip=false` | R6 |
| W9 | `the real strip keeps eight buttons at 866 and 730 pt` | `DuoStatusStrip(send: ...)` as `above`: eight `DuoShortcutRow` slots, no overflow exception, with right inset 85 and with top padding 20 | R1, R3 |
| B1 | `the landscape bar is 48 pt with no bottom inset` | `MaterialApp(theme: ThemeData(useMaterial3: false))`, view 951x669, `FakeViewPadding(bottom: 34, right: 85)`, `Scaffold(bottomNavigationBar: DuoLandscapeBar(color: ..., child: Row(spaceBetween, [Row(six IconButtons), IconButton])))`: `tester.getRect(find.byType(BottomAppBar))` is y 621 to 669 (height 48); every `IconButton` is at least 40 x 40; every `Icon` is 24; the icons are in the built order from left to right; the last button's right edge <= 866 | R4, D1 |
| B2 | `the stock bar on the same view is 82 pt` | the same row in a plain `BottomAppBar(elevation: 10, ...)`: height 82. Records the base value the change removes | R4 |

Existing tests are not edited. `flutter/test/duo_split_test.dart` stays as it is, including
`:256-259`, `:600-618` and `:638-659`, which prove that an unflagged body and `duoSplitFrom`
behave as before in landscape (D4).

Write the tests first and see them fail to compile or fail (red), then make the edits.

## Requirement and done-when map

| Item | Edits | Tests |
| --- | --- | --- |
| R1 | E1 `duoLandscapeFrom`, E3c, E3e, E5 `landscapeStrip: true` | L1, L2, L3, W1, W2, W7, W9 |
| R2 | E3e (child offset, opaque strip), E3f, E4 | W1, W5 |
| R3 | E1 `duoLandscapeStripInsets`, E3e | L5, W3, W4, W9 |
| R4 | E1 `DuoLandscapeBar`, E5 `getBottomAppBar` | B1, B2 |
| R5 | E2 gate, defaults false; `duoSplitFrom` unedited | L4, L6, L7, the unmodified Duo suites |
| R6 | E3d | W8, and `duo_split_test.dart:638-659` unmodified |
| R7 | E3c (`didChangeDependencies`, `_onFold`, `_onAspect`) | W6, W7 |
| D1 | | L1, W1, B1 |
| D2 | | L2, W2 |
| D3 | | W3 (and L5) |
| D4 | | L6, L7, `duo_split_test.dart` unmodified |
| D5 | | L3 |
| D6 | | focused gate below |
| D7 | E6 | read the row in the diff |

## Focused gate

This repo has no `scripts/reading_suites.py` and no `scripts/tests/`, so there is no
`reading_suites.py` line and no scratch-git or selftest-coverage lint to add; the suites below
are the Duo suites the spec names (D6) plus the new file. Prepare once, from the main checkout:
`bash /Users/lucas/rustdesk-duo/duo/prep-worktree.sh /Users/lucas/rustdesk-duo/.dispatch-workspaces/landscape-shows-top-strip`
(copies the gitignored `generated_bridge*.dart`; without them every test fails to compile on
`model.dart:49`), then `flutter pub get` in the worktree's `flutter/` if `.dart_tool` is
missing (the planner already ran it; it changed no tracked file). Run over `ssh mbp`, in
`/Users/lucas/rustdesk-duo/.dispatch-workspaces/landscape-shows-top-strip/flutter`, with
`/Users/lucas/development/flutter/bin` on `PATH`:

```bash
flutter analyze lib/mobile/duo/duo_landscape.dart lib/mobile/duo/duo_split.dart lib/mobile/duo/duo_fold.dart lib/mobile/pages/remote_page.dart lib/models/model.dart test/duo_landscape_test.dart test/duo_split_test.dart
flutter test test/duo_split_test.dart test/duo_resolution_test.dart test/duo_deck_test.dart test/duo_status_strip_test.dart test/duo_landscape_test.dart
git -C .. status --short
```

Baseline, recorded by the planner on 2026-12-14 in the main checkout at the same commit
`ba404fedb` (the worktree had no bridge files yet): the four existing suites give
`+73: All tests passed!`; `flutter analyze` on `duo_split.dart`, `duo_fold.dart`,
`remote_page.dart`, `model.dart` and `duo_split_test.dart` gives `16 issues found`, none of
them an error.

Pass conditions:

- Analyze: still 16 issues on the five old files and the same list (save the base list to a
  file outside the worktree before editing and `diff` it, line numbers aside); 0 issues in the
  two new files. Analyze exits non-zero at the base too, so judge by the list, not by the
  exit code.
- Test: all pass, 73 old tests plus the 18 new ones, no existing test edited
  (`git diff ba404fedb -- flutter/test/duo_split_test.dart flutter/test/duo_resolution_test.dart flutter/test/duo_deck_test.dart flutter/test/duo_status_strip_test.dart` is empty).
- Status: only the planned files changed; `flutter/ios/Runner.xcodeproj/project.pbxproj`,
  `generated_bridge*.dart` and `pubspec.lock` are not in the diff.

Do not run the full suite. Builds, installs and the device check are the captain's.

## Forks and open questions

**F1 (needs the captain's ruling; the plan has a default). What "shorter bar" means.** The
bar's content is 48 pt at the base; the 34 pt above 48 is the bottom safe-area inset. Options:

| Option | Bar total | Notes |
| --- | --- | --- |
| A (planned default): 48 pt content, no bottom inset | 48 (from 82) | Meets R4 to the letter and gives the change Lucas asked for. The home indicator, when iOS shows it, lies over the bar's bottom centre, where the bar has no button (`spaceBetween`, `page:711`); `getSize` already assumes it auto-hides in landscape (`model:2357`). The session hides the system overlays (`page:141`) |
| B: keep the inset, content 40 pt | 74 | Needs `IconButton` constraints of 40; saves 8 pt only. Then `pictureBottom` must become `viewHeight - max(56, 40 + padding.bottom)`, the canvas is no longer symmetric and the picture moves up 13 pt |
| C: keep everything | 82 | R4 already holds at the base; no visible change |

With A the fits test and the layout do not use `padding.bottom`. If the captain rules B, E1's
`pictureBottom` and the numbers table change as stated; nothing else does.

**Q1. View styles other than adaptive.** The fits test uses the fitted (adaptive) picture
height, from the aspect only, like the portrait layouts. With the original or a custom scale
the picture can be larger than the canvas with or without the strip; the strip then shows for
a wide peer and the canvas is 112 pt shorter. Planned as stated; say so if "original" must mean
no strip.

**Q2. Soft keyboard in landscape.** The strip stays while the keyboard shows (as in portrait),
so the picture's room is 56 pt less than today with the keyboard up. The alternative (hide
the strip under a keyboard) needs the raw view insets inside the body, because the `Scaffold`
removes them from the body's `MediaQuery`. Planned: the strip stays.

## Risks

- **`screen` in landscape on the device.** The decision needs `geometry.screen == DuoScreen.inner`
  to keep the cover screen out (out of scope in the spec). If the plugin reports `unknown` in
  landscape, no strip shows and the bar stays 82 pt. The `DuoSplit:` line prints `screen=` and
  `layout=`, so the device check shows it at once.
- **A top status bar in landscape was not seen on the device** (the items sit in the right
  column, top padding 0). The `padding.top > 0` path is covered by tests only (W3).
- **Live Activity overlay.** In `s9.png` iOS draws an expanded Live Activity over x 540 to 935,
  y 15 to 178. It is a system overlay with no frame given to the app; it can cover the strip's
  right buttons while it is expanded. Not handled.
- **Key-help tools.** The canvas height ignores the key-help rect while it is smaller than the
  room below `pictureBottom`, as in the portrait strip layouts (`split:368-369`). Not changed.
- **Camera page.** `getSize` is shared, so the gate E2 is what keeps `view_camera_page.dart`
  unchanged; L7 covers it.
- **Global count in `DuoFold`.** A leaked count would keep the landscape canvas on with no
  strip. `dispose` and `reset()` release it; L7 checks the release.
- **Gesture-help bar** (`page:1045`) keeps its 82 pt; out of scope.

## Out of plan

No change to `duoSplitFrom`, `duoFitAreaFrom`, `duo_status_strip.dart`, `duo_deck.dart`,
`duo_resolution.dart`, the Rust code, the iOS project, or any existing test. No auto-fit in
landscape. No commit, build or install by the implementer beyond the unit's normal commits.

## Captain rulings (plan review, 2026-12-14)

Reviewed against the spec by the captain (claude-opus-5-5). Approved with these rulings:

- **F1:** take the plan default. On a Duo inner screen in landscape the bar is 48 pt in total, with no bottom safe-area inset. Lucas asked for a shorter bar; the device check confirms the home-indicator area still works.
- **Q1:** accepted. The fits test uses the fitted (adaptive) picture height only.
- **Q2 (changed):** in landscape, hide the strip while the soft keyboard shows (MediaQuery viewInsets.bottom > 0, or the same keyboard-visible signal the remote page uses), and show it again when the keyboard hides. Landscape has little height with the keyboard up, so the picture gets the room. Add one test for this. Portrait is unchanged: its strip stays while the keyboard shows.
