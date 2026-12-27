import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Keeps the app looking the same from small phones to tablets.
class AppLayout {
  const AppLayout._();

  /// Widest a screen's content gets. Tablets, unfolded phones and landscape
  /// show the same phone layout centred, instead of stretching it.
  static const double maxContentWidth = 600;

  /// Android's own "Largest" font setting is 1.3. Past this, amounts and
  /// buttons no longer fit side by side on a phone.
  static const double maxTextScale = 1.5;

  /// For `MaterialApp.builder`.
  static Widget appBuilder(BuildContext context, Widget? child) {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: maxTextScale,
      child: child ?? const SizedBox.shrink(),
    );
  }
}

/// Centres [child] in a column of at most [AppLayout.maxContentWidth].
class CenteredContent extends StatelessWidget {
  const CenteredContent({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final sideGap = math.max(
      0.0,
      (media.size.width - AppLayout.maxContentWidth) / 2,
    );
    // A camera cutout inside the gap no longer touches the content.
    EdgeInsets trim(EdgeInsets insets) => insets.copyWith(
      left: math.max(0, insets.left - sideGap),
      right: math.max(0, insets.right - sideGap),
    );
    final width = media.size.width - 2 * sideGap;
    return Center(
      child: SizedBox(
        width: width,
        child: MediaQuery(
          data: media.copyWith(
            size: Size(width, media.size.height),
            padding: trim(media.padding),
            viewPadding: trim(media.viewPadding),
          ),
          child: child,
        ),
      ),
    );
  }
}
