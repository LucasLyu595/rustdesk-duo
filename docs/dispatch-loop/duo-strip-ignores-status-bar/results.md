---
name: duo-strip-ignores-status-bar-results
description: "The Duo's top strip, the split and the fit area no longer depend on the iOS status bar's top padding in the strip layouts; the strip is 160 pt narrower while the bar shows; widget tests change the padding and prove it."
metadata:
  node_type: results
  type: project
  work_type: code
  status: stable
  work_unit: duo-strip-ignores-status-bar
  modified: 2026-12-03
generated:
  by: claude/claude-sonnet-5-5
  session: 36bc1b01-f874-4ba4-ad49-cf63f853ac03
  at: 2026-12-03T04:09:30-08:00
---

# Results: the strip ignores the status bar

Candidate commit: b12c6964a (working tree on base 82da70724, uncommitted; gates ran on it)

Ran as claude-sonnet-5-5. Files changed: `flutter/lib/mobile/duo/duo_split.dart` (E1-E5, new `kDuoStatusBarItemsReserve`), `flutter/lib/mobile/pages/remote_page.dart` (`_updateRect` call), `flutter/test/duo_split_test.dart` (T1, T2, T2a), `flutter/test/duo_resolution_test.dart` (T3).

## Acceptance → tests

| Done-when | Proven by |
| --- | --- |
| D1. Padding 0 → 60 → 0 leaves strip top and height, fit area, picture bottom equal; strip 669 / 509 / 669 wide; `onFoldChanged` 0 | `staysUnderTheStatusBar` x3 in `duo_split_test.dart`: `crease 16:9`, `crease 4:3`, `flat` |
| D1. Eight buttons fit in 509 x 79 | `the squeezed strip keeps its eight buttons` |
| D2. Old padding tests updated | `a top padding of 60: the strip stays at the top`; `duoCanvasHeight caps the height above the split only` (399.5, new 355.5 case) |
| D2. With the fix reverted the D1 test fails | Red check below |
| R3. Fit area independent of padding; fallbacks keep it | `a top padding does not change the fit area in the strip layouts` in `duo_resolution_test.dart` |
| R5. One log line per bar change, `bar=` field | `a status bar change prints one line`; `a branch change prints one line` unchanged |
| D3. Duo tests and analyze pass | Gate section |
| R1 for the held crease (review nit 4) | `held crease: a status bar does not move the strip or the picture` (captain, after review) |

## Gate

| Command | Exit status | Result |
| --- | --- | --- |
| `flutter pub get` (from `flutter/`) | exit 0 | no tracked file changed (`git status`) |
| `flutter analyze lib/mobile/duo lib/mobile/pages/remote_page.dart test/duo_split_test.dart test/duo_resolution_test.dart`, before edits | exit 1 (infos only) | 2 issues: `remote_page.dart` `WillPopScope` (508) and `withOpacity` (1408) |
| same, after edits | exit 1 (infos only) | 2 issues, the same two (`withOpacity` now at 1406); none new |
| Gate 1: `flutter test test/duo_split_test.dart test/duo_resolution_test.dart test/duo_deck_test.dart test/duo_status_strip_test.dart` | exit 0 | 63 passed, 0 failed |
| Gate 3: red check (stash `duo_split.dart`, run `--plain-name 'a status bar does not move'`) | exit 1 (expected) | 3 of 3 cases fail with assertion failures; after `git stash pop` gate 1 exit 0 |
| Gate 4: `flutter test test/duo_*_test.dart` | exit 0 | 84 passed, 0 failed |

## Red check output

Run with `duo_split.dart` stashed (old code), only that file; the page edit compiles against the old split:

```
Expected: Rect:<Rect.fromLTRB(0.0, 0.0, 509.0, 79.2)>
  Actual: Rect:<Rect.fromLTRB(0.0, 60.0, 669.0, 116.0)>
the strip always shows crease 16:9: a status bar does not move the strip or the fit area [E]
Expected: Rect:<Rect.fromLTRB(0.0, 0.0, 509.0, 56.0)>
  Actual: Rect:<Rect.fromLTRB(0.0, 60.0, 669.0, 116.0)>
the strip always shows crease 4:3: a status bar does not move the strip or the fit area [E]
Expected: Rect:<Rect.fromLTRB(0.0, 0.0, 509.0, 60.0)>
  Actual: Rect:<Rect.fromLTRB(0.0, 60.0, 669.0, 120.0)>
the strip always shows flat: a status bar does not move the strip or the fit area [E]
Some tests failed.
```

## Deviations

- Environment: the worktree lacked the git-ignored generated files `flutter/lib/generated_bridge.dart` and `flutter/lib/generated_bridge.freezed.dart` (tests failed to compile on `model.dart`). I copied both from the main checkout `/Users/lucas/rustdesk-duo/flutter/lib/`. They are git-ignored; no tracked file changed.
- No plan value or API needed a fix. `dart format` also reflowed existing lines that the unit does not change (`remote_page.dart` two hunks, `duo_split.dart` the child `Positioned` height, `duo_resolution_test.dart` four hunks, `duo_split_test.dart` two hunks); the captain reverted all of them after review (finding 1, 2).

Cleanup: none (the two copied ignored files stay in the worktree; the stash was popped, no stash left)

## Captain verification (claude-opus-5-5, after review)

| Command | Exit status | Result |
| --- | --- | --- |
| Gate 1 focused, before review fixes | exit 0 | 63 passed |
| Gate 4 `flutter test test/duo_*_test.dart --reporter=compact`, after review fixes | exit 0 | 85 passed (84 + the held-crease test) |
| Analyze (same 4 paths), after review fixes | exit 1 (infos only) | the same 2 base infos in `remote_page.dart`; none new |
| Red check: `duo_split.dart` set to `HEAD`, `flutter test test/duo_split_test.dart --plain-name "status bar"` | exit 1 (expected) | 5 failures, all rect or log assertions (3 D1 cases, held crease, log line), no compile error; fixed file restored after |

Producer record: `native_producer.py record` refused the MBP worktree path (`--workdir must be an existing
directory`: the captain runs on the M6, the worktree is on the MBP over ssh). The producer identity is the
Agent-tool implementer run as `claude-sonnet-5-5` (stated in its report); no ledger record exists.

## Review dispositions (loop-reviewer, claude-fable-5-2: APPROVE-WITH-NITS)

| # | Finding | Disposition |
| --- | --- | --- |
| 1 | should-fix: format-only hunks in `remote_page.dart` outside `_updateRect` | fixed: reverted (also the other unrelated reflows) |
| 2 | should-fix: Deviations text named only the test code as reflowed | fixed: text corrected above |
| 3 | nit: laptop pose with an inner band and a shown bar now has `pictureTop` 56 (was pad + 56) | intended (R1); spec R5 now says so; the crease tests pin the branch |
| 4 | nit: no widget test for the held crease under a shown bar | fixed: new widget test |
| 5 | nit: log test pumps once after the reset | fixed: pumps twice |
| 6 | nit: candidate commit placeholder | fixed at commit time |

## Known limitations

- The 160 pt reserve comes from one screenshot; iOS gives no item frames. Items on the bar's left are out of scope.
- No device check was run; that step belongs to the captain after the install.
