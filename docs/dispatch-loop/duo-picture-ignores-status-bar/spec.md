---
name: duo-picture-ignores-status-bar-spec
description: "On the Duo inner screen in portrait, the remote picture's top and bottom stay at the split's pictureTop/pictureBottom whatever the iOS status bar's height, and the squeezed strip ends where the status-bar items begin, with Hold Quit as far from them as Mission is from the left edge."
metadata:
  node_type: spec
  type: project
  work_type: code
  status: stable
  work_unit: duo-picture-ignores-status-bar
  modified: 2026-12-03
generated:
  by: claude/claude-opus-5-5
  session: 36bc1b01-f874-4ba4-ad49-cf63f853ac03
  at: 2026-12-03T04:29:46-08:00
---

# Spec: the picture ignores the status bar

Base: `duo-mode` at `5705f9d07`. Worktree:
`/Users/lucas/rustdesk-duo/.dispatch-workspaces/duo-picture-ignores-status-bar`. Work type: `code`.
Follows unit `duo-strip-ignores-status-bar` (`799a561db`), which fixed the strip and the fit area.

## Intent (Lucas, relayed by the parent session, 2026-12-03)

After `799a561db` the strip stays put, but the picture still moves about 3 pt when the status bar
comes or goes. "Yes, fix it": the picture's top and bottom stay the same in both states.

Second request (Lucas, relayed, 2026-12-03): with the bar shown, the status bar's Sleep icon is drawn
over "Hold Quit". "They should remain the same padding as mission to left." In the squeezed state the
gap from Hold Quit's right end to the first status-bar item must equal the gap from the left edge to
Mission, for a realistic worst case of items on the right. The stretch state stays as it is.

## Evidence

Two inner-display screenshots after the install of `799a561db` (16:9 crease layout, portrait,
connected to the M6), 3 px per pt, measured by a column scan at x = 30 px:

| File | Bar | Picture top | Picture bottom |
| --- | --- | --- | --- |
| `~/rustdesk-duo-logs/screens/duo-042217.png` | shown (Sleep Focus, clock, Wi-Fi, timer) | 246 px = 82.0 pt | 1367 px = 455.7 pt |
| `~/rustdesk-duo-logs/screens/duo-042309.png` | hidden | 238 px = 79.3 pt | 1366 px = 455.3 pt |

The split's `pictureTop` for 16:9 is 79.19 pt and `pictureBottom` 455.5 pt. So with the bar shown
the picture starts at 82 pt: the shown bar's `padding.top` on the Duo is about 82 pt, not the
60 pt the earlier units assumed.

Status-bar items in `duo-042217.png` (top 230 px; status-bar items are white, brightness > 0.85;
strip labels are grey, < 0.85, checked on `duo-042309.png` where no item shows):

| Item | x (pt) |
| --- | --- |
| Sleep (bed) icon | 472.0-512.0 |
| clock 04:22 | 523.3-562.7 |
| Wi-Fi icon in the battery ring (79) | 586.3-615.7 |
| "13m" live-activity pill (text to 638.7, border to about 646) | 620.0-646 |
| strip, squeezed by 160 pt: Mission label starts | 50.0 |
| strip, stretched: Mission label starts | 65.7 |

So the items start at 472 pt, 37 pt left of the 160 pt reserve (509 pt). The cluster is
right-aligned (in `fail-1.png`, clock and ring only, it starts at 545 pt). The battery shows as the ring.
A cellular icon would add about 24 pt to the left. Worst case: items from 472 - 24 = 448 pt.

The shortcut row (`duo_shortcuts.dart`, `DuoShortcutRow`) is a centred row of equal slots, each
`min(72, width / 8)`; the strip (`duo_status_strip.dart`) pads the row and the status line by 40 pt
on each side. Stretched (669 pt): slots of 72, row 46.5-622.5, symmetric. A 448 pt box with 40 pt
padding leaves 368 pt, below 8 x `kDuoShortcutSlotMin` (52) = 416, so only 5 buttons would show.

## Cause (confirmed in code at `5705f9d07`)

`split` = `flutter/lib/mobile/duo/duo_split.dart`.

| # | Where | Effect when `padding.top` > `pictureTop` |
| --- | --- | --- |
| C1 | `duoPictureOffset` (`max(0, pictureTop - paddingTop)`) | the child's `Positioned` top is clamped to 0 |
| C2 | the child's own `SafeArea` (`remote_page.dart:567`) | adds the full `padding.top`, so the canvas starts at `padding.top` (82), not `pictureTop` (79.19) |
| C3 | `duoCanvasHeight` (`pictureBottom - max(pictureTop, paddingTop)`) | the canvas is 373.5 pt, not 376.3, so the 16:9 picture is scaled down and keeps its bottom |

This hits every strip layout whose `pictureTop` is below the bar: crease 16:9 (79.19), crease 4:3
or no aspect (56), flat (60).

Why the tests of `799a561db` did not catch it: they used `padding.top` 60, which is below every
`pictureTop` but one (flat 60, equal), and their child was a bare `SizedBox`, so they measured the
child's `Positioned` rect, not the canvas inside the child's `SafeArea`. No test called
`duoCanvasHeight` with a padding above `pictureTop` in a strip layout except one line that pinned
the old (wrong) value 355.5.

## Requirements

R1. In the strip layouts (`DuoSplit.pictureTop > 0`), the canvas inside the child's `SafeArea`
starts at `pictureTop` and ends at `pictureBottom` for any `padding.top` (0, 60, 82, 100 pt):
`duoPictureOffset` returns `pictureTop - paddingTop`, which may be negative; the child's
`Positioned` uses it as is, and its height stays `pictureBottom - offset`. The body's `Stack` clips
the part above the view top (only the `SafeArea` inset is there).

R2. `duoCanvasHeight` in the strip layouts is `min(h, pictureBottom - pictureTop)`, independent of
`paddingTop`. In the fallback layouts (`pictureTop == 0`) it keeps today's value.

R3. Touch mapping and the key-help rect stay correct without a change outside `split`:
`input_model.dart` subtracts `padding.top` from the child-local position, and the canvas is at
child-local `y = padding.top` in both old and new code; `_updateRect` uses `duoPictureOffset`, so
it follows the new offset.

R4. The strip box stays where `799a561db` put it (top 0, height `pictureTop`, full width with the bar
hidden, right end in by `kDuoStatusBarItemsReserve` (221 pt, R6) with the bar shown). It gets an opaque black backing across the full
width, so the reserved area at its right and the child's `SafeArea` inset under it neither show the
canvas color nor pass taps to the remote canvas. The `above` widget's own rect does not change.

R6. Squeeze geometry. `kDuoStatusBarItemsReserve` becomes 221 pt (669 - 448), so with the bar
shown the strip box is `[0, 448]`. The strip's side padding is `min(40, (width - 420) / 2)`, at least 0
(420 = 8 slots of 52.5 pt, a little above `kDuoShortcutSlotMin` so rounding cannot drop to 5 buttons).
At 669 pt the padding stays 40 and the stretched look does not change. At 448 pt the padding is 14 and
the slots are 52.5 pt, so Mission's slot starts 14 pt from the left edge and Hold Quit's slot ends 14 pt
before 448: the same gap at the slot level. The visible labels differ in width ("Hold Quit" is wider
than "Mission"), so the visible gaps differ by about half that difference (about 5 pt on the device).
With fewer items than the worst case (no cellular icon, or no Focus), the right gap is larger by the
free space. iOS gives no frames for the items, so this fixed worst case is the most stable choice.

R5. No change in landscape, on the cover screen, in the fallback layouts, to the fit area, to the
held crease, to the resume hook and to the `DuoSplit:` log line (`offset=` may now be negative).

## Done when

D1. Widget tests pump `DuoSplitBody` whose child is `SafeArea(child: SizedBox.expand(key: ...))`,
like the page. For crease 16:9, crease 4:3, flat and the held crease, with `padding.top` 0, 60,
82 and back to 0, the inner box's rect equals `Rect.fromLTRB(0, pictureTop, 669, pictureBottom)`
each time; `onFoldChanged` does not fire. With the fix reverted, the 82 pt cases fail.

D2. `duoCanvasHeight(900, 82, view, aspect: 16 / 9)` on the crease is 376.31 (was 373.5), and the
old 355.5 line becomes 376.31; the fallback values stay. A tap in the reserved area at the
strip's right end with the bar shown does not reach the child.

D2a. With the bar shown (padding 82) and the real `DuoStatusStrip` (stub sender) as `above`, the
eight shortcut slots are all present, Mission's slot left equals `448 - ` Hold Quit's slot right, and
Hold Quit's slot right is at most 448 - 14. With the bar hidden, the slots are 72 pt, from 46.5 to 622.5
(today's stretched look). The earlier test "the squeezed strip keeps its eight buttons" moves to the
448 pt box.

D3. `flutter test test/duo_*_test.dart` and `flutter analyze` on the touched files pass, with no
new issue.

## Owned files

`flutter/lib/mobile/duo/duo_split.dart`, `flutter/lib/mobile/duo/duo_status_strip.dart` (side
padding only), `flutter/test/duo_split_test.dart`, `flutter/test/duo_status_strip_test.dart` (only if a
value there changes), this unit's docs, and
`docs/DUO.md` (captain, after the install). Never stage `flutter/ios/Runner.xcodeproj/project.pbxproj`.
