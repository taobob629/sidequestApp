import 'dart:math' as math;
import 'dart:ui' show DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Keep the navigator (including overlays) mounted as the available area changes.
class AppViewport extends StatelessWidget {
  const AppViewport({super.key, required this.builder});

  final WidgetBuilder builder;

  static Rect contentBounds(MediaQueryData media) {
    final screen = Offset.zero & media.size;
    for (final feature in media.displayFeatures) {
      if (feature.type != DisplayFeatureType.hinge &&
          !(feature.type == DisplayFeatureType.fold &&
              feature.state == DisplayFeatureState.postureHalfOpened)) {
        continue;
      }
      final gap = feature.bounds;
      if (!gap.isFinite || gap.width < 0 || gap.height < 0) continue;
      if (gap.top <= 1 &&
          gap.bottom >= screen.bottom - 1 &&
          gap.left > 0 &&
          gap.right < screen.right) {
        return Rect.fromLTWH(0, 0, gap.left, screen.height);
      }
      if (gap.left <= 1 &&
          gap.right >= screen.right - 1 &&
          gap.top > 0 &&
          gap.bottom < screen.bottom) {
        return Rect.fromLTWH(0, 0, screen.width, gap.top);
      }
    }
    return screen;
  }

  @override
  Widget build(BuildContext context) {
    return ScreenUtilInit(
      designSize: const Size(375, 812),
      minTextAdapt: true,
      splitScreenMode: true,
      rebuildFactor: (before, after) =>
          before.size != after.size || !listEquals(before.displayFeatures, after.displayFeatures),
      builder: (context, _) {
        final media = MediaQuery.of(context);
        final bounds = contentBounds(media);
        final pane = media.removeDisplayFeatures(bounds).copyWith(size: bounds.size);
        // ScreenUtilInit reads the whole FlutterView. Scale controls within the pane.
        ScreenUtil.configure(
          data: pane,
          designSize: Size(math.max(375, bounds.width / 1.2), math.max(812, bounds.height / 1.2)),
        );
        return ColoredBox(
          color: const Color(0xFF0A0A0A),
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox.fromSize(
              size: bounds.size,
              child: ClipRect(
                child: MediaQuery(
                  data: pane,
                  child: Builder(builder: builder),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
