import 'dart:async';
import 'dart:math';

import 'package:duo_display/duo_display.dart';
import 'package:flutter/material.dart';

import '../../models/model.dart' show PeerInfo;
import 'duo_fold.dart';
import 'duo_landscape.dart';
import 'duo_shortcuts.dart' show kDuoShortcutMinExtent;

/// Where the remote picture ends and the deck starts, from the top of the view.
@immutable
class DuoSplit {
  const DuoSplit(
      {required this.pictureBottom,
      required this.deckTop,
      this.rowBand,
      this.pictureTop = 0});

  final double pictureBottom;
  final double deckTop;

  /// The band the deck's session row sits in, when the picture rests on it.
  final Rect? rowBand;

  /// Where the picture starts, from the view's top, when it sits below a top
  /// strip; 0 without a strip. It does not depend on the top padding.
  final double pictureTop;

  @override
  bool operator ==(Object other) =>
      other is DuoSplit &&
      other.pictureBottom == pictureBottom &&
      other.deckTop == deckTop &&
      other.rowBand == rowBand &&
      other.pictureTop == pictureTop;

  @override
  int get hashCode => Object.hash(pictureBottom, deckTop, rowBand, pictureTop);
}

/// The share of a portrait view given to the picture when the fold reports no
/// usable band.
const double kDuoPictureFraction = 0.45;

/// The least height above a picture that shows [DuoSplitBody.above].
const double kDuoStripMinExtent = 24;

/// The largest share of a flat inner view the picture may take.
const double kDuoFlatPictureFraction = 0.6;

/// The strip above a flat picture without a band, clear of the inner screen's
/// rounded top corners.
const double kDuoTopClear = 60;

/// The width kept free at the strip's right end while the status bar shows:
/// iOS draws the bar's items there, and gives no frame for them. The worst
/// case seen starts at 448 pt of the 669 pt inner view (Focus, clock, Wi-Fi
/// ring, live activity, and room for a cellular icon).
const double kDuoStatusBarItemsReserve = 221;

/// How long the strip keeps [kDuoStatusBarItemsReserve] after the top padding
/// returns to 0: iOS reports the padding at the start of the status bar's
/// fade-out, and the bar's items stay visible during it.
const Duration kDuoStatusBarFadeHold = Duration(milliseconds: 500);

/// How long the strip takes to widen after the hold.
const Duration kDuoStripWiden = Duration(milliseconds: 200);

Rect? _usableBand(DuoGeometry? geometry, Size viewSize) {
  final band = geometry?.hinge;
  if (band != null &&
      !band.isEmpty &&
      band.width > band.height &&
      band.top > 0 &&
      band.bottom < viewSize.height) {
    return band;
  }
  return null;
}

/// The peer's current display width / height, or null when unknown.
double? duoPeerAspect(PeerInfo? pi) {
  final d = pi?.tryGetDisplayIfNotAllDisplay();
  if (d == null || d.width <= 0 || d.height <= 0) return null;
  return d.width / d.height;
}

/// The split for a Duo in portrait, or null (not a Duo, or a landscape view).
DuoSplit? duoSplitFrom(DuoGeometry? geometry, Size viewSize,
    {required bool isDuo, double? aspect, Rect? held}) {
  if (!isDuo || viewSize.width >= viewSize.height) return null;
  final band = _usableBand(geometry, viewSize);
  final laptop = geometry != null && laptopFoldFrom(geometry) != null;
  final crease =
      band != null && geometry?.screen == DuoScreen.inner ? band : held;
  if (crease != null) {
    const strip = kDuoShortcutMinExtent;
    final fitted =
        aspect == null ? strip : crease.top - viewSize.width / aspect;
    return DuoSplit(
        pictureBottom: crease.top,
        deckTop: crease.top,
        rowBand: crease,
        pictureTop: min(crease.top, max(strip, fitted)));
  }
  if (geometry?.screen == DuoScreen.inner && !laptop && aspect != null) {
    final y = min(kDuoTopClear + viewSize.width / aspect,
        kDuoFlatPictureFraction * viewSize.height);
    return DuoSplit(pictureBottom: y, deckTop: y, pictureTop: kDuoTopClear);
  }
  if (band != null) {
    return DuoSplit(pictureBottom: band.top, deckTop: band.bottom);
  }
  final y = kDuoPictureFraction * viewSize.height;
  return DuoSplit(pictureBottom: y, deckTop: y);
}

/// Where the picture child starts, from the view's top. The child insets its
/// canvas by [paddingTop], so below a top strip the child starts that much
/// above [DuoSplit.pictureTop]; the result is negative when the padding is
/// the larger. 0 without a strip.
double duoPictureOffset(DuoSplit? split, double paddingTop) =>
    split == null || split.pictureTop <= 0 ? 0 : split.pictureTop - paddingTop;

/// [duoPictureOffset] for the current layout, the landscape strip included.
double currentDuoPictureOffset(Size viewSize, EdgeInsets padding,
    {double? aspect, double keyboard = 0}) {
  final land = currentDuoLandscape(viewSize,
      aspect: aspect, padding: padding, keyboard: keyboard);
  if (land != null) return land.pictureTop - padding.top;
  return duoPictureOffset(
      currentDuoSplit(viewSize, aspect: aspect), padding.top);
}

Rect? _heldBand(Size viewSize) {
  final fold = DuoFold.instance;
  final geometry = fold.geometry.value;
  final band = _usableBand(geometry, viewSize);
  // A band as wide as the view belongs to this view, not to the screen or
  // orientation the app just left.
  if (band != null &&
      geometry?.screen == DuoScreen.inner &&
      band.left.abs() < 1 &&
      (band.width - viewSize.width).abs() < 1) {
    fold.holdBand(viewSize, band);
  }
  return fold.heldBand(viewSize);
}

DuoSplit? currentDuoSplit(Size viewSize, {double? aspect}) =>
    duoSplitFrom(DuoFold.instance.geometry.value, viewSize,
        isDuo: DuoFold.instance.isDuo,
        aspect: aspect,
        held: _heldBand(viewSize));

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

bool _flatWithoutBand(DuoGeometry? geometry, Size viewSize) =>
    geometry?.screen == DuoScreen.inner &&
    _usableBand(geometry, viewSize) == null &&
    laptopFoldFrom(geometry!) == null;

/// Whether auto-fit wants a mode at least as wide as the picture area: the
/// picture rests on the crease or fills the width below the top strip.
bool duoFitFullWidthFrom(DuoGeometry? geometry, Size viewSize,
        {required bool isDuo, Rect? held}) =>
    duoSplitFrom(geometry, viewSize, isDuo: isDuo, held: held)?.rowBand !=
        null ||
    (isDuo &&
        viewSize.width < viewSize.height &&
        _flatWithoutBand(geometry, viewSize));

bool currentDuoFitFullWidth(Size viewSize) =>
    duoFitFullWidthFrom(DuoFold.instance.geometry.value, viewSize,
        isDuo: DuoFold.instance.isDuo, held: _heldBand(viewSize));

Size? currentDuoFitArea(Size viewSize, {double paddingTop = 0}) =>
    duoFitAreaFrom(DuoFold.instance.geometry.value, viewSize,
        isDuo: DuoFold.instance.isDuo,
        paddingTop: paddingTop,
        held: _heldBand(viewSize));

/// Lays [child] above the iPhone Duo's split and a plain area below it.
/// Without a split, [child] fills the whole body. [child] keeps its State across
/// changes.
class DuoSplitBody extends StatefulWidget {
  const DuoSplitBody({
    super.key,
    required this.child,
    this.below,
    this.above,
    this.onFoldChanged,
    this.aspect,
    this.aspectChanged,
    this.landscapeStrip = false,
    this.holdStatusReserve = false,
  });

  final Widget child;

  /// Shown below the split; defaults to [DuoSplitPlaceholder].
  final Widget? below;

  /// Shown above the picture when there is room.
  final Widget? above;

  /// Called when the split changes, not at mount.
  final VoidCallback? onFoldChanged;

  /// The peer picture's width / height, or null when unknown.
  final ValueGetter<double?>? aspect;

  /// Notifies when [aspect] may have changed.
  final Listenable? aspectChanged;

  /// Shows [above] in landscape too, when the picture keeps its size below it
  /// and no soft keyboard shows.
  final bool landscapeStrip;

  /// Keeps the strip's status-bar reserve for [kDuoStatusBarFadeHold] after
  /// the top padding returns to 0, then widens the strip over
  /// [kDuoStripWiden]. Off: the strip widens in the same frame.
  final bool holdStatusReserve;

  @override
  State<DuoSplitBody> createState() => _DuoSplitBodyState();
}

class _DuoSplitBodyState extends State<DuoSplitBody>
    with WidgetsBindingObserver {
  DuoSplit? _split;
  DuoLandscape? _land;
  Size? _view;
  EdgeInsets _pad = EdgeInsets.zero;
  double _keyboard = 0;
  double _top = 0;
  bool _reserve = false;
  bool _widen = false;
  Timer? _reserveTimer;
  bool _wasLandView = false;
  String? _logged;

  DuoSplit? _current() =>
      currentDuoSplit(_view!, aspect: widget.aspect?.call());

  DuoLandscape? _currentLand() => !widget.landscapeStrip
      ? null
      : currentDuoLandscape(_view!,
          aspect: widget.aspect?.call(), padding: _pad, keyboard: _keyboard);

  bool _landView() => widget.landscapeStrip && currentDuoLandscapeView(_view!);

  @override
  void initState() {
    super.initState();
    if (widget.landscapeStrip) DuoFold.instance.addLandscapeStrip();
    WidgetsBinding.instance.addObserver(this);
    DuoFold.instance.geometry.addListener(_onFold);
    widget.aspectChanged?.addListener(_onAspect);
  }

  @override
  void didUpdateWidget(DuoSplitBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.aspectChanged != widget.aspectChanged) {
      oldWidget.aspectChanged?.removeListener(_onAspect);
      widget.aspectChanged?.addListener(_onAspect);
    }
    if (oldWidget.landscapeStrip != widget.landscapeStrip) {
      if (widget.landscapeStrip) {
        DuoFold.instance.addLandscapeStrip();
      } else {
        DuoFold.instance.removeLandscapeStrip();
      }
      if (_view != null) {
        final land = _currentLand();
        if (land != _land) {
          _land = land;
          // The parent is rebuilding; the canvas follows after this frame.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) widget.onFoldChanged?.call();
          });
        }
        _wasLandView = _landView();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (widget.landscapeStrip) DuoFold.instance.removeLandscapeStrip();
    DuoFold.instance.geometry.removeListener(_onFold);
    widget.aspectChanged?.removeListener(_onAspect);
    _reserveTimer?.cancel();
    super.dispose();
  }

  // Keeps the strip's status-bar reserve through the bar's fade-out. The
  // picture, the canvas and the log use the real padding, not this.
  void _holdReserve(double wasTop) {
    _widen = false;
    if (_top > 0) {
      _reserveTimer?.cancel();
      _reserveTimer = null;
      _reserve = true;
      return;
    }
    // No drop: a pending hold keeps its end.
    if (wasTop <= 0) return;
    _reserveTimer?.cancel();
    _reserveTimer = null;
    if (!widget.holdStatusReserve) {
      _reserve = false;
      return;
    }
    _reserveTimer = Timer(kDuoStatusBarFadeHold, () {
      _reserveTimer = null;
      if (!mounted) return;
      setState(() {
        _reserve = false;
        _widen = true;
      });
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final first = _view == null;
    _view = MediaQuery.sizeOf(context);
    _pad = MediaQuery.paddingOf(context);
    final wasTop = _top;
    _top = _pad.top;
    _holdReserve(wasTop);
    _keyboard = _keyboardInset();
    final split = _current();
    final land = _currentLand();
    final changed = split != _split || land != _land;
    _split = split;
    _land = land;
    _wasLandView = _landView();
    if (!first && changed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onFoldChanged?.call();
      });
    }
  }

  // The Scaffold removes the view insets from the body's MediaQuery, so read
  // the view's own.
  double _keyboardInset() =>
      MediaQueryData.fromView(View.of(context)).viewInsets.bottom;

  @override
  void didChangeMetrics() {
    if (!mounted || _view == null) return;
    final keyboard = _keyboardInset();
    if (keyboard == _keyboard) return;
    _keyboard = keyboard;
    final land = _currentLand();
    if (land == _land) return;
    setState(() => _land = land);
    widget.onFoldChanged?.call();
  }

  void _onFold() {
    final split = _current();
    final land = _currentLand();
    // A late screen report can turn the view into a Duo's inner landscape
    // view with the strip still off: the page's bottom bar follows it.
    final landView = _landView();
    final viewChanged = landView != _wasLandView;
    _wasLandView = landView;
    if (split == _split && land == _land) {
      if (viewChanged) widget.onFoldChanged?.call();
      return;
    }
    setState(() {
      _split = split;
      _land = land;
    });
    widget.onFoldChanged?.call();
  }

  void _onAspect() {
    final split = _current();
    final land = _currentLand();
    if (split != _split || land != _land) {
      setState(() {
        _split = split;
        _land = land;
      });
    }
  }

  void _log(
      DuoSplit? split, DuoLandscape? land, double top, double stripHeight) {
    final strip = widget.above != null && stripHeight >= kDuoStripMinExtent;
    final buttons = strip && stripHeight >= kDuoShortcutMinExtent;
    final bar = _top > 0 ? 'shown' : 'hidden';
    final layout = widget.landscapeStrip && currentDuoLandscapeView(_view!)
        ? 'landscape'
        : split == null
            ? 'none'
            : split.rowBand != null
                ? 'crease'
                : split.pictureTop > 0
                    ? 'flat'
                    : 'fallback';
    final branch = '$layout $strip $buttons $bar';
    if (branch == _logged) return;
    _logged = branch;
    final g = DuoFold.instance.geometry.value;
    final band = g?.hinge;
    String n(double? v) => v == null ? 'none' : v.toStringAsFixed(1);
    debugPrint('DuoSplit: layout=$layout strip=$strip buttons=$buttons '
        'bar=$bar offset=${n(top)} pad=${n(_top)} '
        'view=${n(_view?.width)}x${n(_view?.height)} '
        'band=${n(band?.top)}+${n(band?.height)} '
        'held=${split?.rowBand != null && split?.rowBand != band} '
        'screen=${g?.screen.name} pose=${g?.posture.name} '
        'aspect=${widget.aspect?.call()?.toStringAsFixed(3)} '
        'side=${n(_pad.left)}/${n(_pad.right)}');
  }

  @override
  Widget build(BuildContext context) {
    final split = _split;
    final land = _land;
    return ColoredBox(
      color: Colors.black,
      child: LayoutBuilder(builder: (context, constraints) {
        final height = constraints.maxHeight;
        final top = land != null
            ? land.pictureTop - _top
            : duoPictureOffset(split, _top);
        final stripHeight = land?.pictureTop ?? split?.pictureTop ?? 0.0;
        final insets = land != null
            ? duoLandscapeStripInsets(_pad,
                reserve: kDuoStatusBarItemsReserve, barShown: _reserve)
            : EdgeInsets.only(right: _reserve ? kDuoStatusBarItemsReserve : 0);
        _log(split, land, top, stripHeight);
        return Stack(children: [
          // A negative top is clipped by the Stack (Clip.hardEdge).
          Positioned(
            top: top,
            left: 0,
            right: 0,
            height: max(
                0.0,
                (split == null ? height : min(split.pictureBottom, height)) -
                    top),
            child: widget.child,
          ),
          if (stripHeight > 0)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: stripHeight,
              // Opaque and full width: hides the child's inset under the
              // strip and takes the taps in the side insets and in the width
              // kept free for the status bar.
              child: ColoredBox(
                color: Colors.black,
                child: widget.above != null && stripHeight >= kDuoStripMinExtent
                    ? AnimatedPadding(
                        padding: insets,
                        duration: _widen ? kDuoStripWiden : Duration.zero,
                        curve: Curves.easeOut,
                        // Later rebuilds must not animate the insets.
                        onEnd: () => _widen = false,
                        child: widget.above!,
                      )
                    : null,
              ),
            ),
          if (split != null && height > split.deckTop)
            Positioned(
              top: split.deckTop,
              left: 0,
              right: 0,
              bottom: 0,
              child: widget.below ?? const DuoSplitPlaceholder(),
            ),
        ]);
      }),
    );
  }
}

/// Empty, non-interactive stand-in for the area below the fold.
class DuoSplitPlaceholder extends StatelessWidget {
  const DuoSplitPlaceholder({super.key});

  @override
  Widget build(BuildContext context) => const ColoredBox(color: Colors.black);
}

/// The canvas height to use: [h] without a split, else capped to the picture
/// area. Below a top strip the cap does not depend on [paddingTop].
double duoCanvasHeight(double h, double paddingTop, Size viewSize,
    {double? aspect,
    EdgeInsets padding = EdgeInsets.zero,
    double keyboard = 0}) {
  final split = currentDuoSplit(viewSize, aspect: aspect);
  if (split == null) {
    final land = currentDuoLandscape(viewSize,
        aspect: aspect, padding: padding, keyboard: keyboard);
    if (land == null) return h;
    return max(0, min(h, land.pictureBottom) - land.pictureTop);
  }
  final top = split.pictureTop > 0 ? split.pictureTop : paddingTop;
  return max(0, min(h, split.pictureBottom - top));
}
