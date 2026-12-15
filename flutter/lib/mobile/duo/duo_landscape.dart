import 'dart:math';

import 'package:duo_display/duo_display.dart';
import 'package:flutter/material.dart';

import 'duo_fold.dart';
import 'duo_shortcuts.dart'
    show kDuoShortcutMinExtent, kDuoShortcutSlotMax, kDuoShortcuts;
import 'duo_status_strip.dart' show duoStripSidePadding;

/// The bottom bar's height on a Duo in landscape.
const double kDuoLandscapeBarExtent = 48;

/// An icon button's width in the landscape bar (Material's default).
const double kDuoLandscapeBarButton = 48;

/// The width the landscape bar's buttons spread over, centred in [width]:
/// its first and last button centres sit under the centres of the top
/// strip's first and last shortcut slots on a strip of the same width.
double duoLandscapeBarSpan(double width) {
  final inner = max(0.0, width - 2 * duoStripSidePadding(width));
  final slot = min(kDuoShortcutSlotMax, inner / kDuoShortcuts.length);
  return min(width, (kDuoShortcuts.length - 1) * slot + kDuoLandscapeBarButton);
}

/// Rounding room in the fits test.
const double kDuoLandscapeFitSlack = 0.01;

/// The picture area below the landscape strip, from the view's top.
@immutable
class DuoLandscape {
  const DuoLandscape({required this.pictureTop, required this.pictureBottom});

  final double pictureTop;
  final double pictureBottom;

  @override
  bool operator ==(Object other) =>
      other is DuoLandscape &&
      other.pictureTop == pictureTop &&
      other.pictureBottom == pictureBottom;

  @override
  int get hashCode => Object.hash(pictureTop, pictureBottom);

  @override
  String toString() => 'DuoLandscape($pictureTop, $pictureBottom)';
}

/// True on a Duo's inner screen with a view wider than tall.
bool duoLandscapeViewFrom(DuoGeometry? geometry, Size viewSize,
        {required bool isDuo}) =>
    isDuo &&
    viewSize.width > viewSize.height &&
    geometry?.screen == DuoScreen.inner;

/// The landscape strip layout, or null: not a Duo's inner screen in landscape,
/// an unknown aspect, a soft keyboard showing ([keyboard] > 0), or a picture
/// that would shrink below the strip.
DuoLandscape? duoLandscapeFrom(DuoGeometry? geometry, Size viewSize,
    {required bool isDuo,
    double? aspect,
    EdgeInsets padding = EdgeInsets.zero,
    double keyboard = 0}) {
  if (!duoLandscapeViewFrom(geometry, viewSize, isDuo: isDuo)) return null;
  if (aspect == null || aspect <= 0 || keyboard > 0) return null;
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
/// view's right edge). [barShown] overrides the top padding as the sign that
/// the bar shows: true while the reserve is held after the bar hid.
EdgeInsets duoLandscapeStripInsets(EdgeInsets padding,
        {required double reserve, bool? barShown}) =>
    EdgeInsets.only(
        left: padding.left,
        right: max(padding.right, (barShown ?? padding.top > 0) ? reserve : 0));

bool currentDuoLandscapeView(Size viewSize) =>
    duoLandscapeViewFrom(DuoFold.instance.geometry.value, viewSize,
        isDuo: DuoFold.instance.isDuo);

/// Null unless a body with the landscape strip is mounted.
DuoLandscape? currentDuoLandscape(Size viewSize,
        {double? aspect,
        EdgeInsets padding = EdgeInsets.zero,
        double keyboard = 0}) =>
    DuoFold.instance.landscapeStrip
        ? duoLandscapeFrom(DuoFold.instance.geometry.value, viewSize,
            isDuo: DuoFold.instance.isDuo,
            aspect: aspect,
            padding: padding,
            keyboard: keyboard)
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
