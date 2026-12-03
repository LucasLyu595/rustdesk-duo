---
name: duo-strip-ignores-status-bar-spec
description: "The Duo's top strip keeps a fixed top edge and the auto-fit area stays fixed on the inner screen in portrait; the strip stretches to full width while the iOS status bar is hidden and squeezes clear of the bar's right-hand item cluster while it shows."
metadata:
  node_type: spec
  type: project
  work_type: code
  status: stable
  work_unit: duo-strip-ignores-status-bar
  modified: 2026-12-03
generated:
  by: claude/claude-opus-5-5
  session: 36bc1b01-f874-4ba4-ad49-cf63f853ac03
  at: 2026-12-03T04:03:27-08:00
---

# Spec: the strip ignores the status bar

Base: `duo-mode` at `82da70724`. Worktree:
`/Users/lucas/rustdesk-duo/.dispatch-workspaces/duo-strip-ignores-status-bar`. Work type: `code`.

## Intent (Lucas, 2026-12-03)

The Duo is unfolded, in portrait, connected. When the iOS status bar shows an extra item (for
example the Sleep Focus indicator), the top function strip (Mission / Spotlight / Desktop / Win
Shot and the status line) moves down. The strip must not move.

Change (Lucas, relayed by the parent session, 2026-12-03): "I think it might not just stay put,
but also able to stretch when status bar is empty, and squeeze when icons". So: the strip's top
edge stays fixed; with no status-bar items the strip uses the full width and the top area; with
items the strip's content stays clear of them (narrower or shifted sideways), but the strip never
moves down and the picture area never shrinks; the auto-fit area is the same in both cases.

## Cause (confirmed in code)

`split` = `flutter/lib/mobile/duo/duo_split.dart`, at `82da70724`.

| # | Where | What it does with `MediaQuery.padding.top` |
| --- | --- | --- |
| C1 | `split:84` crease branch | strip room starts at `paddingTop`: `pictureTop >= paddingTop + 56` |
| C2 | `split:94` flat branch | `pictureTop = paddingTop + kDuoTopClear` |
| C3 | `DuoSplitBody.build`, `Positioned(top: _top, height: top)` | the strip is drawn at `y = padding.top` |
| C4 | `duoFitAreaFrom` (`split:138-144`) | area height subtracts `paddingTop` (flat) or `max(pictureTop, paddingTop)` |

With the status bar hidden the inner view has `padding.top == 0`: the 2026-11-22 screenshot
`~/rustdesk-duo-logs/screens/upsidedown-fix-2.png` shows the strip text at the top edge
(`y ≈ 5-20 pt`), and the strip is drawn at `y = padding.top`. When iOS shows the status bar
(a Focus change, the soft keyboard, a dialog), `padding.top` becomes about 60 pt (earlier unit
`duo-strip-always-shows`, spec line 34). Then C3 moves the strip 60 pt down, C1 moves the picture
down with it (16:9: `pictureTop` 79 → 116), and C4 shrinks the fit area, so auto-fit can pick a
new Mac resolution. That is the move Lucas sees.

The child keeps its own `SafeArea` (`remote_page.dart:567`), so the picture offset in the body is
`pictureTop - padding.top` (`duoPictureOffset`). That stays correct and is not changed.

## What Flutter can see of the status bar

| Signal | Value on the Duo inner view | Use |
| --- | --- | --- |
| `MediaQuery.padding.top` | 0 with the bar hidden (strip drawn at `y = padding.top` sits at the top edge in `upsidedown-fix-2.png`); about 60 pt with the bar shown (unit `duo-strip-always-shows`, spec line 34) | bar shown = `padding.top > 0` |
| `MediaQuery.viewPadding.top` | the same as `padding.top` at the top (`viewInsets` only change the bottom, for the keyboard) | no extra information |
| `UIStatusBarManager.statusBarFrame` (native) | the full-width bar rect: the same height as above, no item positions | not needed; no plugin change |
| Frames or count of the bar's items | no public iOS API (only private views); the `duo_display` plugin channel has none | not available |

So iOS gives no reliable signal for the item area, only "bar shown" and its height. The item
position comes from the one screenshot of the inner view with the bar shown
(`~/rustdesk-duo-logs/screens/fail-1.png`, 2026-11-22, 3x): the items sit in one right-hand cluster,
time at x ≈ 545 pt and a status ring to x ≈ 645 pt, y ≈ 23-67 pt; the left part of the bar is empty.
A Focus indicator is drawn next to the time, so the cluster grows to the left by about 30 pt.

## Requirements

R1. In the strip layouts (crease, held crease, flat without a band on the inner screen), the
strip's rect, `DuoSplit.pictureTop`, `pictureBottom`, `deckTop` and `rowBand` do not depend on
`padding.top`. The strip is drawn from the body's top (`y = 0`, the inner view's top inset with
the status bar hidden) to `pictureTop`. The fixed clears stay: crease `pictureTop >= 56`
(`kDuoShortcutMinExtent`), flat `pictureTop = kDuoTopClear` (60). `duoSplitFrom` and
`currentDuoSplit` lose their `paddingTop` parameter, so no caller can bring it back.

R2. The strip shows when `pictureTop >= kDuoStripMinExtent` (24), not when the picture offset
does. Its top is 0 and its height is `pictureTop`, whatever `padding.top` is.

R2a. Stretch and squeeze. With the bar hidden (`padding.top == 0`) the strip spans the full view
width (stretch; today's look). With the bar shown (`padding.top > 0`) the strip's right edge moves
in by a fixed `kDuoStatusBarItemsReserve` = 160 pt (squeeze), so its content (status line and
buttons, which keep their 40 pt side padding) ends at x = 669 - 160 - 40 = 469 pt, left of the
cluster with a Focus item (≈ 515 pt). The strip's top and height do not change. On the 669 pt view
the squeezed button row is 429 pt wide, so all eight buttons stay (8 × `kDuoShortcutSlotMin` 52 =
416). The squeeze changes only the strip's width: the split, the picture and the fit area do not
change, and `onFoldChanged` does not fire.

R3. `duoFitAreaFrom` / `currentDuoFitArea` give the same area for any `padding.top` in the strip
layouts: height `pictureBottom - pictureTop` (crease, held crease), and
`kDuoFlatPictureFraction * h - kDuoTopClear` (flat without a band). So a status bar that appears
does not start a re-fit. The fallback branches (cover screen, outer band, no geometry) keep today's
`paddingTop` use.

R4. The picture placement is unchanged in the hidden-bar case. With a shown bar taller than
`pictureTop`, the picture starts at `padding.top` (as today: `duoPictureOffset` and
`duoCanvasHeight` keep their `paddingTop`), and only the canvas height shrinks. The fit area does
not.

R5. No change in landscape, on the cover screen, in laptop pose with the bar hidden (an inner band
takes the crease branch, so with the bar shown it follows R1 like the crease), in upside-down
portrait (it uses the same view and branches), or to the held-crease logic, the resume hook (`_duoResumed`) and the
`DuoSplit:` log line (same fields plus `bar=shown|hidden`; `strip`/`buttons` now come from
`pictureTop`; a bar change logs one line).

## Done when

D1. A widget test pumps `DuoSplitBody` with a strip in the crease layout (16:9 and 4:3) and in the
flat layout, records the strip rect, the child rect's bottom, `currentDuoFitArea` and the
`onFoldChanged` count, then sets `tester.view.padding` to `top: 60` (and back to 0), pumps, and
asserts: the strip's top and height, the fit area and the picture bottom are equal; the strip is
669 pt wide at padding 0 and 509 pt wide at padding 60; `onFoldChanged` did not fire. A second test
pumps `DuoStatusStrip` with a sender in a 509 × 79 box and finds all eight buttons.

D2. Existing tests that pinned the old padding behavior are updated to the R1-R4 values (the
"a top padding of 60" strip test, `duoCanvasHeight` crease values with padding 50); every other
Duo test passes unchanged. With the fix reverted, the D1 test fails.

D3. `flutter test test/duo_*_test.dart` and `flutter analyze` on the touched files pass.

## Out of scope

Hiding the status bar harder, the keyboard-up status bar policy, a native item-frame probe (no
public API), and items on the bar's left side (none seen; the reserve covers the right only).

## Owned files

`flutter/lib/mobile/duo/duo_split.dart`, `flutter/lib/mobile/pages/remote_page.dart`
(the `currentDuoSplit` call at `_updateRect` only), `flutter/test/duo_split_test.dart`,
`flutter/test/duo_resolution_test.dart`, this unit's docs, and `docs/DUO.md` (captain, after the
install). Never stage `flutter/ios/Runner.xcodeproj/project.pbxproj`.
