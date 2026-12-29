import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sq_hub_app/widget/app_viewport.dart';

import '../tool/duo_preview.dart';

void main() {
  const window = MediaQueryData(size: Size(951, 669));
  const regions = {
    'size': [950.8, 669.2],
    'divisions': [
      [305, 80, 40, 669], // Partial region continuing outside the window.
      [455.5, 0.2, 40, 668.6],
    ],
  };

  test('a full-height UIKit division wins over a partial region', () {
    final pane = withDuoRegions(window, regions);
    expect(AppViewport.contentBounds(pane), const Rect.fromLTWH(0, 0, 455.5, 669));
    expect(pane.displayFeatures, hasLength(1));
    expect(withDuoRegions(window, null), same(window));
    expect(
      withDuoRegions(window, {
        'size': [951, 669],
        'divisions': [],
        'occlusions': [
          [100, 0, 33, 31],
        ],
      }),
      same(window),
    );
  });

  test('rotation ignores old metrics and recognizes a horizontal zero-width crease', () {
    const rotated = MediaQueryData(size: Size(669, 951));
    expect(withDuoRegions(rotated, regions), same(rotated));
    final pane = withDuoRegions(rotated, {
      'size': [669, 951],
      'divisions': [
        [0, 455, 669, -2],
        [0, 484, 669, 0],
      ],
    });
    expect(AppViewport.contentBounds(pane), const Rect.fromLTWH(0, 0, 669, 484));
  });

  test('Flutter hinge takes precedence over conflicting UIKit data', () {
    final hinged = window.copyWith(
      displayFeatures: [
        const DisplayFeature(
          bounds: Rect.fromLTWH(470, 0, 11, 669),
          type: DisplayFeatureType.hinge,
          state: DisplayFeatureState.unknown,
        ),
      ],
    );
    expect(withDuoRegions(hinged, regions), same(hinged));
    expect(AppViewport.contentBounds(hinged).width, 470);
  });
}
