---
name: landscape-shows-top-strip-spec
description: "On the unfolded Duo in landscape, the session shows the top status strip above the picture when the peer's aspect leaves room, and the blue bottom control bar is shorter."
metadata:
  node_type: spec
  type: project
  work_type: code
  status: approved
  work_unit: landscape-shows-top-strip
  modified: 2026-12-14
generated:
  by: claude/claude-opus-5-5
  session: 95a41f32-298e-442d-bccb-b7170e07bea7
  at: 2026-12-14T13:05:00-08:00
---

# Spec: landscape shows the top strip, with a shorter bottom bar

Repo: MBP `~/rustdesk-duo` (`/Users/lucas/rustdesk-duo`), branch `duo-mode`, base `ba404fedb`. Flutter app in `flutter/`.

## Why

Lucas, 2026-12-14, after using a session to the M4 on the unfolded Duo in landscape: "can you also add bar for landscape mode if resolution support? and the blue bar below is unnecessarily tall?"

## Observed today (unfolded Duo, landscape, session to the M4 at 1920x1080, 16:9)

Screenshot `s9.png` (951x669 pt, inner screen, landscape):

| Area | Extent (pt, approx.) |
| --- | --- |
| Empty black band above the picture | y 0 to about 90 |
| Picture (16:9) | x 0 to about 866, y about 90 to 587 |
| Black column right of the picture (iOS safe area / status items) | x about 866 to 951 |
| Blue `BottomAppBar` (`getBottomAppBar()` in `remote_page.dart`) | y about 587 to 669, about 82 pt tall, icons about 24 pt |

In portrait the Duo layouts (`duoSplitFrom` in `duo_split.dart`) put `DuoStatusStrip` (peer name, latency, clock and eight shortcut buttons: Mission, Spotlight, Desktop, Switch, Win Shot, Copy, Paste, Hold Quit) above the picture and the deck below it. `duoSplitFrom` returns null for any view with width >= height, so landscape has no strip and uses the stock RustDesk bottom bar.

## Required behavior

R1. **Landscape strip.** On a Duo (`DuoFold.instance.isDuo`), when the view is landscape (width > height) and the peer aspect is known, show the same `DuoStatusStrip.forSession` strip at the top of the body, full height `kDuoShortcutMinExtent` (56 pt), when the picture still fits at its full fitted size below it. "Fits" means: with the strip at the top and the (shortened) bottom bar at the bottom, the height left is at least the picture height that the current view style would give without the strip, i.e. the picture does not shrink because of the strip. When it does not fit (for example a 4:3 or taller peer), landscape stays as today: no strip.

R2. **Picture below the strip.** With the landscape strip shown, the picture starts below the strip (no overlap, no tap reaching the picture through the strip), keeps its size and aspect, and the canvas/auto-fit area excludes the strip so the Mac picture is not cut or scaled differently by the strip. The picture may move down; empty space goes below the picture or is shared evenly, never covering the picture.

R3. **Status bar in landscape.** If iOS shows a status bar in landscape (top padding > 0), the strip follows the portrait rule: strip top edge stays at the view top, and the strip's right end moves in by the existing reserve (`kDuoStatusBarItemsReserve`) so its buttons do not sit under the bar's items. If the safe area has a right inset, the strip's content keeps clear of it (the strip background may extend under it).

R4. **Shorter bottom bar in landscape.** On a Duo in landscape, the blue bottom control bar is at most 48 pt tall (content height, excluding any bottom safe-area inset iOS adds), with the same buttons in the same order, icons still at least 24 pt and tap targets at least 40 pt. Portrait and non-Duo devices are unchanged (in portrait the Duo deck already replaces this bar).

R5. **No change elsewhere.** Portrait layouts (crease, held crease, flat, fallback), the cover screen, the deck, keyboard behavior, and non-Duo devices behave exactly as before. `_duoDeckActive` stays false in landscape (the deck must not replace the bottom bar in landscape).

R6. **Log.** The existing one-line `DuoSplit:` debug log (`_log` in `duo_split.dart`) reports the landscape layout with a distinct value (for example `layout=landscape strip=true|false`), once per change, like the portrait lines.

R7. **Rotation.** Rotating between portrait and landscape mid-session switches layouts without a stale strip, a stuck deck, or a wrong canvas size (the existing `onFoldChanged` → `canvasModel.updateViewStyle()` path, or equivalent, must run when the landscape strip appears or disappears).

## Done when

D1. Widget/unit tests in `flutter/test/` cover, on a landscape Duo view of 951x669 with a 16:9 peer (1920x1080): strip rect `0,0` to full width x 56 at padding 0; picture rect starts at y >= 56 and has the same size it has without the strip; bottom bar content height <= 48.

D2. Tests cover a landscape Duo view with a 4:3 peer (1024x768) on the same view: no strip, layout as before.

D3. Tests cover top padding > 0 in landscape: strip top stays at 0, strip right end moved in by `kDuoStatusBarItemsReserve`.

D4. Tests prove portrait layouts are unchanged (existing portrait tests pass unmodified) and that `currentDuoSplit` / `_duoDeckActive` stay null/false in landscape.

D5. Tests cover the fits/does-not-fit boundary: an aspect exactly at the boundary and one just above it.

D6. `flutter analyze` on the touched files shows no new issue, and all Duo tests pass: `flutter test test/duo_split_test.dart test/duo_resolution_test.dart test/duo_deck_test.dart test/duo_status_strip_test.dart` plus any new test file.

D7. `docs/DUO.md` gains a numbered row for this change in the same table style as rows 21-23, "installed/device check pending" until the captain checks it on the Duo.

## Constraints

- Only the Flutter app on the MBP. No Rust or server changes. Do not touch `flutter/ios/Runner.xcodeproj/project.pbxproj` (uncommitted signing edit; never stage it).
- Existing tests are not weakened or deleted. New layout logic lives in `lib/mobile/duo/` where possible, with `remote_page.dart` changes kept to wiring.
- Builds, installs and device steps are the captain's; workers run only focused `flutter test` / `flutter analyze` over `ssh mbp` in `~/rustdesk-duo/flutter`.

## Out of scope

The landscape cover screen (folded), a deck in landscape, changing the strip's buttons, and the iOS status bar's own appearance.
