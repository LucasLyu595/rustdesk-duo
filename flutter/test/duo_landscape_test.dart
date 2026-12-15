import 'dart:math';

import 'package:duo_display/duo_display.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/mobile/duo/duo_fold.dart';
import 'package:flutter_hbb/mobile/duo/duo_landscape.dart';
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

DuoGeometry _outer() => const DuoGeometry(
    posture: DuoPosture.closed,
    screen: DuoScreen.outer,
    hinge: null,
    hingeAngle: null);

const view = Size(951, 669);
const aboveKey = Key('above');
const belowKey = Key('below');
const pictureKey = Key('picture');

void _setView(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// The picture rect of the adaptive scale (model.dart), centred in a canvas of
/// [width] x [canvasHeight] whose top is at [top].
Rect pictureRect(double canvasHeight, double aspect, double width,
    {double top = 0}) {
  const ph = 1000.0;
  final pw = aspect * ph;
  final scale = min(width / pw, canvasHeight / ph);
  final w = pw * scale;
  final h = ph * scale;
  return Rect.fromLTWH((width - w) / 2, top + (canvasHeight - h) / 2, w, h);
}

void main() {
  tearDown(DuoFold.instance.reset);

  group('duoLandscapeFrom', () {
    test('16:9 fits: the picture area is 56 to 613', () {
      const want = DuoLandscape(pictureTop: 56, pictureBottom: 613);
      expect(
          duoLandscapeFrom(_flat(), view, isDuo: true, aspect: 16 / 9), want);
      expect(
          duoLandscapeFrom(_flat(), view,
              isDuo: true,
              aspect: 16 / 9,
              padding: const EdgeInsets.only(right: 85)),
          want);
    });

    test('4:3 does not fit', () {
      expect(duoLandscapeFrom(_flat(), view, isDuo: true, aspect: 1024 / 768),
          isNull);
      expect(
          duoLandscapeFrom(_flat(), view,
              isDuo: true,
              aspect: 1024 / 768,
              padding: const EdgeInsets.only(right: 85)),
          isNull);
    });

    test('the boundary aspect fits and a taller picture does not', () {
      expect(duoLandscapeFrom(_flat(), view, isDuo: true, aspect: 951 / 557),
          isNotNull);
      expect(duoLandscapeFrom(_flat(), view, isDuo: true, aspect: 951 / 557.5),
          isNull);
      const pad = EdgeInsets.only(right: 85);
      expect(
          duoLandscapeFrom(_flat(), view,
              isDuo: true, aspect: 866 / 557, padding: pad),
          isNotNull);
      expect(
          duoLandscapeFrom(_flat(), view,
              isDuo: true, aspect: 866 / 557.5, padding: pad),
          isNull);
    });

    test(
        'portrait, the cover screen, a non-Duo and an unknown aspect give none',
        () {
      expect(
          duoLandscapeFrom(_flat(), const Size(669, 951),
              isDuo: true, aspect: 16 / 9),
          isNull);
      expect(
          duoLandscapeFrom(_outer(), const Size(678, 466),
              isDuo: true, aspect: 16 / 9),
          isNull);
      expect(duoLandscapeFrom(_flat(), view, isDuo: false, aspect: 16 / 9),
          isNull);
      expect(duoLandscapeFrom(_flat(), view, isDuo: true), isNull);
      expect(duoLandscapeViewFrom(_flat(), view, isDuo: true), isTrue);
      expect(duoLandscapeViewFrom(_flat(), const Size(669, 951), isDuo: true),
          isFalse);
      expect(duoLandscapeViewFrom(_outer(), const Size(678, 466), isDuo: true),
          isFalse);
      expect(duoLandscapeViewFrom(_flat(), view, isDuo: false), isFalse);
    });

    test('a soft keyboard gives none', () {
      expect(
          duoLandscapeFrom(_flat(), view,
              isDuo: true, aspect: 16 / 9, keyboard: 300),
          isNull);
    });

    test('strip insets: side safe areas, and the reserve under a top bar', () {
      EdgeInsets i(EdgeInsets p) =>
          duoLandscapeStripInsets(p, reserve: kDuoStatusBarItemsReserve);
      expect(i(const EdgeInsets.only(right: 85)),
          const EdgeInsets.only(right: 85));
      expect(
          i(const EdgeInsets.only(top: 20)), const EdgeInsets.only(right: 221));
      expect(i(const EdgeInsets.only(top: 20, right: 85)),
          const EdgeInsets.only(right: 221));
      expect(
          i(const EdgeInsets.only(left: 59)), const EdgeInsets.only(left: 59));
    });
  });

  group('with a body', () {
    Widget body(
            {required double aspect,
            VoidCallback? onFoldChanged,
            VoidCallback? onChildDown,
            bool flag = true,
            Listenable? aspectChanged,
            ValueGetter<double>? aspectOf,
            Widget above = const SizedBox.expand(key: aboveKey)}) =>
        Directionality(
          textDirection: TextDirection.ltr,
          child: DuoSplitBody(
            landscapeStrip: flag,
            aspect: aspectOf ?? () => aspect,
            aspectChanged: aspectChanged,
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

    Future<void> mount(WidgetTester tester, Widget w,
        {Size size = view, DuoGeometry? geometry}) async {
      _setView(tester, size);
      DuoFold.instance.update(geometry ?? _flat());
      await tester.pumpWidget(w);
    }

    testWidgets('the split and the deck stay off in landscape', (tester) async {
      await mount(tester, body(aspect: 16 / 9));
      expect(currentDuoSplit(view, aspect: 16 / 9), isNull);
      expect(currentDuoFitArea(view), isNull);
      expect(find.byKey(belowKey), findsNothing);
    });

    testWidgets('without a flagged body landscape is as before',
        (tester) async {
      await mount(tester, body(aspect: 16 / 9, flag: false));
      expect(currentDuoLandscape(view, aspect: 16 / 9), isNull);
      expect(duoCanvasHeight(669, 0, view, aspect: 16 / 9), 669);
      expect(find.byKey(aboveKey), findsNothing);
      await tester.pumpWidget(body(aspect: 16 / 9));
      expect(currentDuoLandscape(view, aspect: 16 / 9), isNotNull);
      await tester.pumpWidget(const SizedBox());
      expect(currentDuoLandscape(view, aspect: 16 / 9), isNull);
      expect(DuoFold.instance.landscapeStrip, isFalse);
    });

    testWidgets('16:9: the strip is at the top and the picture keeps its rect',
        (tester) async {
      await mount(tester, body(aspect: 16 / 9));
      expect(tester.getRect(find.byKey(aboveKey)),
          const Rect.fromLTWH(0, 0, 951, 56));
      final pic = tester.getRect(find.byKey(pictureKey));
      expect(pic.top, 56);
      expect(pic.bottom, 669);
      final canvas = duoCanvasHeight(669, 0, view, aspect: 16 / 9);
      expect(canvas, 557);
      final withStrip = pictureRect(canvas, 16 / 9, 951, top: 56);
      final without = pictureRect(669, 16 / 9, 951);
      expect(withStrip.size, without.size);
      expect(withStrip.top, closeTo(without.top, 0.001));
      expect(withStrip.top, greaterThanOrEqualTo(56));
    });

    testWidgets('4:3: no strip, the child fills the body', (tester) async {
      await mount(tester, body(aspect: 4 / 3));
      expect(find.byKey(aboveKey), findsNothing);
      expect(tester.getRect(find.byKey(pictureKey)),
          const Rect.fromLTWH(0, 0, 951, 669));
      expect(duoCanvasHeight(669, 0, view, aspect: 4 / 3), 669);
    });

    testWidgets(
        'a top padding of 20: the strip stays at the top and ends at '
        'the reserve', (tester) async {
      _setView(tester, view);
      tester.view.padding = const FakeViewPadding(top: 20);
      DuoFold.instance.update(_flat());
      await tester.pumpWidget(body(aspect: 16 / 9));
      final strip = tester.getRect(find.byKey(aboveKey));
      expect(strip.top, 0);
      expect(strip.left, 0);
      expect(strip.height, 56);
      expect(strip.right, 951 - kDuoStatusBarItemsReserve);
      expect(strip.right, 730);
      // The child starts at 56 - 20 and insets its content by the padding.
      expect(tester.getRect(find.byKey(pictureKey)).top, 56);
      expect(
          duoCanvasHeight(669 - 20, 20, view,
              aspect: 16 / 9, padding: const EdgeInsets.only(top: 20)),
          557);
    });

    testWidgets(
        'a right inset of 85: the strip ends at the picture\'s right '
        'edge', (tester) async {
      _setView(tester, view);
      tester.view.padding = const FakeViewPadding(right: 85);
      DuoFold.instance.update(_flat());
      await tester.pumpWidget(body(aspect: 16 / 9));
      expect(tester.getRect(find.byKey(aboveKey)),
          const Rect.fromLTWH(0, 0, 866, 56));
      expect(tester.getRect(find.byKey(pictureKey)).right, 866);
      tester.view.padding = const FakeViewPadding(left: 59);
      await tester.pump();
      expect(tester.getRect(find.byKey(aboveKey)).left, 59);
    });

    testWidgets('a tap on the strip does not reach the picture',
        (tester) async {
      var downs = 0;
      _setView(tester, view);
      tester.view.padding = const FakeViewPadding(top: 20);
      DuoFold.instance.update(_flat());
      await tester.pumpWidget(body(aspect: 16 / 9, onChildDown: () => downs++));
      await tester.tapAt(const Offset(400, 30));
      await tester.tapAt(const Offset(900 - 85, 30));
      expect(downs, 0);
      await tester.tapAt(const Offset(400, 300));
      expect(downs, 1);
    });

    testWidgets(
        'top 20 and right 85: the backing covers the full width and the '
        'content stays clear', (tester) async {
      var downs = 0;
      _setView(tester, view);
      tester.view.padding = const FakeViewPadding(top: 20, right: 85);
      DuoFold.instance.update(_flat());
      await tester.pumpWidget(body(aspect: 16 / 9, onChildDown: () => downs++));
      final backing = tester.getRect(find
          .ancestor(of: find.byKey(aboveKey), matching: find.byType(ColoredBox))
          .first);
      expect(backing, const Rect.fromLTWH(0, 0, 951, 56));
      final content = tester.getRect(find.byKey(aboveKey));
      expect(content.left, 0);
      expect(content.right, 730);
      expect(content.right, lessThanOrEqualTo(866));
      // y 45 is above the strip's bottom and below the child's top (36).
      for (final x in [400.0, 800.0, 900.0, 940.0]) {
        await tester.tapAt(Offset(x, 45));
      }
      expect(downs, 0);
    });

    testWidgets('the landscape decision follows the view padding',
        (tester) async {
      _setView(tester, view);
      tester.view.padding = const FakeViewPadding(right: 85);
      DuoFold.instance.update(_flat());
      await tester.pumpWidget(body(aspect: 1.6));
      const pad = EdgeInsets.only(right: 85);
      expect(currentDuoLandscape(view, aspect: 1.6, padding: pad), isNotNull);
      expect(find.byKey(aboveKey), findsOneWidget);
      tester.view.padding = FakeViewPadding.zero;
      await tester.pump();
      expect(currentDuoLandscape(view, aspect: 1.6), isNull);
      expect(find.byKey(aboveKey), findsNothing);
      tester.view.padding = const FakeViewPadding(right: 85);
      await tester.pump();
      expect(find.byKey(aboveKey), findsOneWidget);
    });

    test('the bottom bar choice reads the live landscape view', () {
      DuoFold.instance.update(_flat());
      expect(currentDuoLandscapeView(view), isTrue);
      expect(currentDuoLandscapeView(const Size(669, 951)), isFalse);
      DuoFold.instance.update(_outer());
      expect(currentDuoLandscapeView(view), isFalse);
      DuoFold.instance.reset();
      expect(currentDuoLandscapeView(view), isFalse);
    });

    testWidgets('flipping the flag adds or removes the strip', (tester) async {
      var changes = 0;
      await mount(tester, body(aspect: 16 / 9, onFoldChanged: () => changes++));
      expect(find.byKey(aboveKey), findsOneWidget);
      await tester.pumpWidget(
          body(aspect: 16 / 9, flag: false, onFoldChanged: () => changes++));
      await tester.pump();
      expect(find.byKey(aboveKey), findsNothing);
      expect(DuoFold.instance.landscapeStrip, isFalse);
      expect(changes, 1);
      await tester
          .pumpWidget(body(aspect: 16 / 9, onFoldChanged: () => changes++));
      await tester.pump();
      expect(find.byKey(aboveKey), findsOneWidget);
      expect(DuoFold.instance.landscapeStrip, isTrue);
      expect(changes, 2);
    });

    testWidgets('a late inner-screen report calls onFoldChanged',
        (tester) async {
      var changes = 0;
      const unsure = DuoGeometry(
          posture: DuoPosture.closed,
          screen: DuoScreen.outer,
          hinge: null,
          hingeAngle: 0);
      await mount(tester, body(aspect: 4 / 3, onFoldChanged: () => changes++),
          geometry: unsure);
      expect(changes, 0);
      DuoFold.instance.update(_flat());
      await tester.pump();
      // 4:3 does not fit: no strip, but the bottom bar's view changed.
      expect(find.byKey(aboveKey), findsNothing);
      expect(changes, 1);
      DuoFold.instance.update(_flat());
      await tester.pump();
      expect(changes, 1);
    });

    testWidgets(
        'rotation switches between the crease layout and the landscape '
        'strip', (tester) async {
      var changes = 0;
      await mount(tester, body(aspect: 16 / 9, onFoldChanged: () => changes++),
          size: const Size(669, 951), geometry: _geo());
      expect(tester.getRect(find.byKey(belowKey)).top, 455.5);
      expect(find.byKey(aboveKey), findsOneWidget);
      _setView(tester, view);
      DuoFold.instance.update(_flat());
      await tester.pump();
      await tester.pump();
      expect(tester.getRect(find.byKey(aboveKey)),
          const Rect.fromLTWH(0, 0, 951, 56));
      expect(find.byKey(belowKey), findsNothing);
      expect(changes, greaterThan(0));
      expect(duoCanvasHeight(669, 0, view, aspect: 16 / 9), 557);
      _setView(tester, const Size(669, 951));
      DuoFold.instance.update(_geo());
      await tester.pump();
      expect(tester.getRect(find.byKey(belowKey)).top, 455.5);
      expect(find.byKey(aboveKey), findsOneWidget);
      expect(currentDuoLandscape(const Size(669, 951), aspect: 16 / 9), isNull);
      expect(duoCanvasHeight(900, 0, const Size(669, 951), aspect: 16 / 9),
          closeTo(376.31, 0.01));
    });

    testWidgets('a changed aspect adds and removes the strip', (tester) async {
      final notifier = ValueNotifier<int>(0);
      var aspect = 16 / 9;
      await mount(tester,
          body(aspect: 0, aspectOf: () => aspect, aspectChanged: notifier));
      expect(find.byKey(aboveKey), findsOneWidget);
      aspect = 4 / 3;
      notifier.value++;
      await tester.pump();
      expect(find.byKey(aboveKey), findsNothing);
      aspect = 16 / 9;
      notifier.value++;
      await tester.pump();
      expect(find.byKey(aboveKey), findsOneWidget);
    });

    testWidgets('a soft keyboard hides the strip and its end shows it again',
        (tester) async {
      var changes = 0;
      await mount(tester, body(aspect: 16 / 9, onFoldChanged: () => changes++));
      expect(find.byKey(aboveKey), findsOneWidget);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pump();
      expect(find.byKey(aboveKey), findsNothing);
      expect(changes, 1);
      // The canvas is the room above the keyboard, with no strip.
      expect(duoCanvasHeight(669 - 300, 0, view, aspect: 16 / 9, keyboard: 300),
          369);
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pump();
      expect(find.byKey(aboveKey), findsOneWidget);
      expect(changes, 2);
    });

    testWidgets('the landscape layout prints one line per change',
        (tester) async {
      final lines = <String>[];
      final saved = debugPrint;
      debugPrint = (String? m, {int? wrapWidth}) => lines.add(m ?? '');
      try {
        List<String> logged() =>
            lines.where((l) => l.startsWith('DuoSplit:')).toList();
        final notifier = ValueNotifier<int>(0);
        var aspect = 16 / 9;
        Widget w() =>
            body(aspect: 0, aspectOf: () => aspect, aspectChanged: notifier);
        await mount(tester, w());
        expect(logged(), hasLength(1));
        expect(logged().single,
            contains('layout=landscape strip=true buttons=true'));
        await tester.pumpWidget(w());
        expect(logged(), hasLength(1));
        aspect = 4 / 3;
        notifier.value++;
        await tester.pump();
        expect(logged(), hasLength(2));
        expect(logged().last, contains('layout=landscape strip=false'));
      } finally {
        debugPrint = saved;
      }
    });

    for (final c in [
      ('right inset 85', const FakeViewPadding(right: 85), 866.0),
      ('top padding 20', const FakeViewPadding(top: 20), 730.0),
    ]) {
      testWidgets('the real strip keeps eight buttons with ${c.$1}',
          (tester) async {
        _setView(tester, view);
        tester.view.padding = c.$2;
        DuoFold.instance.update(_flat());
        await tester.pumpWidget(body(
            aspect: 16 / 9,
            above: DuoStatusStrip(
                now: () => DateTime(2026, 12, 14, 9, 5),
                send: (name,
                    {required alt,
                    required ctrl,
                    required shift,
                    required command}) {})));
        expect(tester.takeException(), isNull);
        expect(tester.getRect(find.byType(DuoStatusStrip)).width, c.$3);
        expect(
            find.byWidgetPredicate((w) =>
                w.key is Key && w.key.toString().contains('duo-shortcut-')),
            findsNWidgets(8));
      });
    }
  });

  group('the bottom bar', () {
    Widget bar(Widget Function(Widget row) wrap) {
      Widget row() => Row(
            mainAxisSize: MainAxisSize.max,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(children: [
                for (final i in [
                  Icons.clear,
                  Icons.tv,
                  Icons.mouse,
                  Icons.keyboard,
                  Icons.build,
                  Icons.more_vert,
                ])
                  IconButton(
                      key: ValueKey(i),
                      color: Colors.white,
                      icon: Icon(i),
                      onPressed: () {}),
              ]),
              IconButton(
                  key: const ValueKey('last'),
                  color: Colors.white,
                  icon: const Icon(Icons.expand_more),
                  onPressed: () {}),
            ],
          );
      return MaterialApp(
        theme: ThemeData(useMaterial3: false),
        home: Scaffold(bottomNavigationBar: wrap(row())),
      );
    }

    testWidgets('the landscape bar is 48 pt with no bottom inset',
        (tester) async {
      _setView(tester, view);
      tester.view.padding = const FakeViewPadding(bottom: 34, right: 85);
      await tester.pumpWidget(
          bar((row) => DuoLandscapeBar(color: Colors.blue, child: row)));
      final rect = tester.getRect(find.byType(BottomAppBar));
      expect(rect.top, 621);
      expect(rect.bottom, 669);
      expect(rect.height, 48);
      final buttons = tester.widgetList<IconButton>(find.byType(IconButton));
      expect(buttons, hasLength(7));
      for (final b in find.byType(IconButton).evaluate()) {
        final s = tester.getSize(find.byWidget(b.widget));
        expect(s.width, greaterThanOrEqualTo(40));
        expect(s.height, greaterThanOrEqualTo(40));
      }
      for (final i in tester.widgetList<Icon>(find.byType(Icon))) {
        expect(
            i.size ??
                IconTheme.of(tester.element(find.byType(Icon).first)).size,
            24);
      }
      final xs = [
        for (final b in find.byType(IconButton).evaluate())
          tester.getTopLeft(find.byWidget(b.widget)).dx
      ];
      expect(xs, orderedEquals([...xs]..sort()));
      expect(tester.getRect(find.byKey(const ValueKey('last'))).right,
          lessThanOrEqualTo(866));
    });

    testWidgets('the stock bar on the same view is 82 pt', (tester) async {
      _setView(tester, view);
      tester.view.padding = const FakeViewPadding(bottom: 34, right: 85);
      await tester.pumpWidget(bar((row) =>
          BottomAppBar(elevation: 10, color: Colors.blue, child: row)));
      expect(tester.getRect(find.byType(BottomAppBar)).height, 82);
    });
  });

  group('the landscape bar span', () {
    test('lines up with the strip slots on the 951 pt Duo view', () {
      // Strip: side padding 40, eight 72 pt slots centred: 187.5 to 763.5,
      // first and last slot centres 223.5 and 727.5.
      final span = duoLandscapeBarSpan(951);
      expect(span, 7 * 72 + 48);
      final left = (951 - span) / 2;
      expect(left + 24, closeTo(223.5, 0.01));
      expect(left + span - 24, closeTo(727.5, 0.01));
    });

    testWidgets('the bar buttons sit under the strip slot centres',
        (tester) async {
      const width = 951.0;
      tester.view.physicalSize = const Size(width * 3, 669 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final keys = List.generate(7, (i) => GlobalKey());
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                      width: width,
                      height: 48,
                      child: Center(
                          child: SizedBox(
                              width: duoLandscapeBarSpan(width),
                              child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    for (final k in keys)
                                      SizedBox(key: k, width: 48, height: 48),
                                  ]))))))));
      final first = tester.getCenter(find.byKey(keys.first)).dx;
      final last = tester.getCenter(find.byKey(keys.last)).dx;
      expect(first, closeTo(223.5, 0.01));
      expect(last, closeTo(727.5, 0.01));
      expect(first, closeTo(width - last, 0.01));
    });

    test('never wider than the bar', () {
      expect(duoLandscapeBarSpan(300), lessThanOrEqualTo(300));
    });
  });
}
