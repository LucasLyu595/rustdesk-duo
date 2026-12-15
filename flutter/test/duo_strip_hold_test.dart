import 'package:duo_display/duo_display.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/mobile/duo/duo_fold.dart';
import 'package:flutter_hbb/mobile/duo/duo_landscape.dart';
import 'package:flutter_hbb/mobile/duo/duo_shortcuts.dart';
import 'package:flutter_hbb/mobile/duo/duo_split.dart';
import 'package:flutter_hbb/mobile/duo/duo_status_strip.dart';
import 'package:flutter_test/flutter_test.dart';

const _band = Rect.fromLTWH(0, 455.5, 669, 40);

DuoGeometry _geo() => const DuoGeometry(
    posture: DuoPosture.book,
    screen: DuoScreen.inner,
    hinge: _band,
    hingeAngle: 90);

DuoGeometry _flat() => const DuoGeometry(
    posture: DuoPosture.open,
    screen: DuoScreen.inner,
    hinge: null,
    hingeAngle: 180);

const aboveKey = Key('above');
const belowKey = Key('below');
const pictureKey = Key('picture');
const _portrait = Size(669, 951);
const _landscape = Size(951, 669);

void _setView(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  addTearDown(tester.view.resetPadding);
}

Widget _body(
        {bool hold = true,
        bool landscape = false,
        VoidCallback? onFoldChanged,
        Widget above = const SizedBox.expand(key: aboveKey)}) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: DuoSplitBody(
        aspect: () => 16 / 9,
        onFoldChanged: onFoldChanged,
        landscapeStrip: landscape,
        holdStatusReserve: hold,
        above: above,
        below: const SizedBox.expand(key: belowKey),
        child: const SafeArea(child: SizedBox.expand(key: pictureKey)),
      ),
    );

double _right(WidgetTester tester) =>
    tester.getRect(find.byKey(aboveKey)).right;

/// The strip's top, left and height, which the width must not change.
Rect _stripLeftEdge(WidgetTester tester) {
  final r = tester.getRect(find.byKey(aboveKey));
  return Rect.fromLTRB(r.left, r.top, 0, r.bottom);
}

/// The rects that must not move while the hold runs.
List<Rect> _still(WidgetTester tester) => [
      tester.getRect(find.byKey(pictureKey)),
      tester.getRect(find.byKey(belowKey)),
      _stripLeftEdge(tester),
    ];

/// Pumps to the end of the hold, then through the widening.
Future<void> _release(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 1));
  await tester.pump(kDuoStripWiden);
  await tester.pump();
}

void main() {
  tearDown(DuoFold.instance.reset);

  group('the strip holds the status-bar reserve', () {
    void bothLayouts(String name, Future<void> Function(WidgetTester) run) {
      testWidgets('crease: $name', (tester) async {
        _setView(tester, _portrait);
        DuoFold.instance.update(_geo());
        await run(tester);
      });
      testWidgets('flat: $name', (tester) async {
        _setView(tester, _portrait);
        DuoFold.instance.update(_flat());
        await run(tester);
      });
    }

    bothLayouts('the reserve stays for 500 ms after the bar hides',
        (tester) async {
      var folds = 0;
      await tester.pumpWidget(_body(onFoldChanged: () => folds++));
      expect(_right(tester), 669);
      final still = _still(tester);
      tester.view.padding = const FakeViewPadding(top: 60);
      await tester.pump();
      expect(_right(tester), 448);
      expect(_still(tester), still);
      tester.view.resetPadding();
      await tester.pump();
      expect(_right(tester), 448);
      expect(_still(tester), still);
      await tester.pump(const Duration(milliseconds: 300));
      expect(_right(tester), 448);
      expect(_still(tester), still);
      await tester.pump(const Duration(milliseconds: 199));
      expect(_right(tester), 448);
      expect(_still(tester), still);
      await _release(tester);
      expect(_right(tester), 669);
      expect(_still(tester), still);
      expect(folds, 0);
      expect(tester.takeException(), isNull);
    });

    bothLayouts('the picture does not move through the sequence',
        (tester) async {
      await tester.pumpWidget(_body());
      final picture = tester.getRect(find.byKey(pictureKey));
      tester.view.padding = const FakeViewPadding(top: 60);
      await tester.pump();
      expect(tester.getRect(find.byKey(pictureKey)), picture);
      tester.view.resetPadding();
      for (final ms in [0, 300, 199, 1, 100, 100]) {
        await tester.pump(Duration(milliseconds: ms));
        expect(tester.getRect(find.byKey(pictureKey)), picture, reason: '$ms');
      }
    });

    testWidgets('the bar shows: the strip squeezes in the first frame',
        (tester) async {
      _setView(tester, _portrait);
      DuoFold.instance.update(_geo());
      await tester.pumpWidget(_body());
      tester.view.padding = const FakeViewPadding(top: 60);
      await tester.pump();
      expect(_right(tester), 448);
      tester.view.resetPadding();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 499));
      await _release(tester);
      expect(_right(tester), 669);
      tester.view.padding = const FakeViewPadding(top: 82);
      await tester.pump();
      expect(_right(tester), 448);
      // Squeeze in the middle of a widening: still one frame.
      tester.view.resetPadding();
      await tester.pump();
      await tester
          .pump(kDuoStatusBarFadeHold + const Duration(milliseconds: 1));
      await tester.pump(const Duration(milliseconds: 100));
      expect(_right(tester), greaterThan(448));
      tester.view.padding = const FakeViewPadding(top: 60);
      await tester.pump();
      expect(_right(tester), 448);
      await tester.pump(const Duration(seconds: 1));
      expect(_right(tester), 448);
    });

    testWidgets('the bar returns within the hold: the strip never widens',
        (tester) async {
      _setView(tester, _portrait);
      DuoFold.instance.update(_geo());
      await tester.pumpWidget(_body());
      final picture = tester.getRect(find.byKey(pictureKey));
      tester.view.padding = const FakeViewPadding(top: 60);
      await tester.pump();
      tester.view.resetPadding();
      await tester.pump();
      expect(_right(tester), 448);
      await tester.pump(const Duration(milliseconds: 150));
      expect(_right(tester), 448);
      tester.view.padding = const FakeViewPadding(top: 60);
      await tester.pump();
      expect(_right(tester), 448);
      for (final ms in [100, 300, 600]) {
        await tester.pump(Duration(milliseconds: ms));
        expect(_right(tester), 448, reason: '$ms');
        expect(tester.getRect(find.byKey(pictureKey)), picture);
      }
    });

    testWidgets('a second drop restarts the hold', (tester) async {
      _setView(tester, _portrait);
      DuoFold.instance.update(_geo());
      await tester.pumpWidget(_body());
      tester.view.padding = const FakeViewPadding(top: 60);
      await tester.pump();
      tester.view.resetPadding();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      tester.view.padding = const FakeViewPadding(top: 60);
      await tester.pump();
      tester.view.resetPadding();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(_right(tester), 448);
      await tester.pump(const Duration(milliseconds: 199));
      expect(_right(tester), 448);
      await _release(tester);
      expect(_right(tester), 669);
    });

    testWidgets('a dependency change with the padding still 0 keeps the end',
        (tester) async {
      _setView(tester, _portrait);
      DuoFold.instance.update(_geo());
      await tester.pumpWidget(_body());
      tester.view.padding = const FakeViewPadding(top: 60);
      await tester.pump();
      tester.view.resetPadding();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      tester.view.padding = const FakeViewPadding(bottom: 10);
      await tester.pump();
      expect(_right(tester), 448);
      await tester.pump(const Duration(milliseconds: 199));
      expect(_right(tester), 448);
      await _release(tester);
      expect(_right(tester), 669);
    });

    testWidgets('disposing the body during a hold leaves no timer',
        (tester) async {
      _setView(tester, _portrait);
      DuoFold.instance.update(_geo());
      await tester.pumpWidget(_body());
      tester.view.padding = const FakeViewPadding(top: 60);
      await tester.pump();
      tester.view.resetPadding();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      // The binding fails a test that ends with a pending timer, so ending
      // here also proves the cancel in dispose.
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('landscape: the top-bar reserve is held too', (tester) async {
      _setView(tester, _landscape);
      DuoFold.instance.update(_flat());
      var folds = 0;
      tester.view.padding = const FakeViewPadding(top: 20, right: 85);
      await tester
          .pumpWidget(_body(landscape: true, onFoldChanged: () => folds++));
      expect(_right(tester), 730);
      final picture = tester.getRect(find.byKey(pictureKey));
      tester.view.padding = const FakeViewPadding(right: 85);
      await tester.pump();
      expect(_right(tester), 730);
      expect(tester.getRect(find.byKey(pictureKey)), picture);
      await tester.pump(const Duration(milliseconds: 499));
      expect(_right(tester), 730);
      expect(tester.getRect(find.byKey(pictureKey)), picture);
      await _release(tester);
      expect(_right(tester), 866);
      expect(tester.getRect(find.byKey(pictureKey)), picture);
      expect(folds, 0);
    });

    testWidgets('the log follows the real padding during the hold',
        (tester) async {
      _setView(tester, _portrait);
      final lines = <String>[];
      final saved = debugPrint;
      debugPrint = (String? m, {int? wrapWidth}) => lines.add(m ?? '');
      try {
        DuoFold.instance.update(_geo());
        await tester.pumpWidget(_body());
        tester.view.padding = const FakeViewPadding(top: 60);
        await tester.pump();
        tester.view.resetPadding();
        await tester.pump();
        List<String> all() =>
            lines.where((l) => l.startsWith('DuoSplit:')).toList();
        expect(all(), hasLength(3));
        expect(all()[2], contains('bar=hidden'));
        expect(all()[2], contains('pad=0.0'));
        await _release(tester);
        expect(all(), hasLength(3));
      } finally {
        debugPrint = saved;
      }
    });

    testWidgets('after the hold the strip widens in at most 250 ms',
        (tester) async {
      expect(
          kDuoStripWiden, lessThanOrEqualTo(const Duration(milliseconds: 250)));
      expect(kDuoStatusBarFadeHold, const Duration(milliseconds: 500));
      _setView(tester, _portrait);
      DuoFold.instance.update(_geo());
      await tester.pumpWidget(_body());
      tester.view.padding = const FakeViewPadding(top: 60);
      await tester.pump();
      tester.view.resetPadding();
      await tester.pump();
      await tester.pump(kDuoStatusBarFadeHold);
      await tester.pump(const Duration(milliseconds: 100));
      expect(_right(tester), greaterThan(448));
      expect(_right(tester), lessThan(669));
      await tester.pump(kDuoStripWiden);
      expect(_right(tester), 669);
    });

    testWidgets('Hold Quit stays clear of the items through the hold',
        (tester) async {
      _setView(tester, _portrait);
      tester.view.padding = const FakeViewPadding(top: 82);
      DuoFold.instance.update(_geo());
      await tester.pumpWidget(_body(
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
      expect(slot('quit').right, lessThanOrEqualTo(448 - 14));
      tester.view.resetPadding();
      await tester.pump();
      for (final ms in [0, 300, 199]) {
        await tester.pump(Duration(milliseconds: ms));
        expect(slot('quit').right, lessThanOrEqualTo(448 - 14), reason: '$ms');
      }
      await _release(tester);
      expect(slot('quit').right, greaterThan(448));
      final widths = {for (final s in kDuoShortcuts) slot(s.id).width};
      expect(widths, hasLength(1));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('without the flag', () {
    testWidgets('the strip widens in the same frame', (tester) async {
      _setView(tester, _portrait);
      DuoFold.instance.update(_geo());
      await tester.pumpWidget(_body(hold: false));
      tester.view.padding = const FakeViewPadding(top: 60);
      await tester.pump();
      expect(_right(tester), 448);
      tester.view.resetPadding();
      await tester.pump();
      await tester.pump();
      expect(_right(tester), 669);
    });
  });

  group('duoLandscapeStripInsets', () {
    test('a held reserve without a top padding', () {
      const pad = EdgeInsets.only(right: 85);
      expect(duoLandscapeStripInsets(pad, reserve: 221, barShown: true).right,
          221);
      expect(
          duoLandscapeStripInsets(const EdgeInsets.only(top: 20, right: 85),
                  reserve: 221, barShown: false)
              .right,
          85);
      expect(duoLandscapeStripInsets(pad, reserve: 221).right, 85);
      expect(
          duoLandscapeStripInsets(const EdgeInsets.only(top: 20, right: 85),
                  reserve: 221)
              .right,
          221);
    });
  });
}
