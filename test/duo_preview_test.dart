import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sq_hub_app/common/colorful_button.dart';
import 'package:sq_hub_app/config/app_config.dart';
import 'package:sq_hub_app/image_utils.dart';
import 'package:sq_hub_app/main.dart' as app;
import 'package:sq_hub_app/ui/pages/home/tab_news_page.dart';
import 'package:sq_hub_app/ui/pages/profile/qrcode/my_qr_code_page.dart';
import 'package:sq_hub_app/utils/storage_manager.dart';
import 'package:sq_hub_app/widget/app_viewport.dart';
import 'package:sq_hub_app/widget/tab_button.dart';

import '../tool/duo_preview.dart';

const _surface = ValueKey('preview');
const _sizes = <String, Size>{
  'phone': Size(390, 844),
  'outer': Size(466, 678),
  'inner': Size(951, 669),
  'book': Size(951, 669),
  'table': Size(669, 951),
  'split': Size(320, 600),
};

Future<void> _resize(WidgetTester tester, String pose) async {
  tester.view.physicalSize = _sizes[pose]!;
  tester.view.displayFeatures = [
    if (pose == 'book' || pose == 'table')
      ui.DisplayFeature(
        bounds: pose == 'book'
            ? const Rect.fromLTWH(455, 0, 41, 669)
            : const Rect.fromLTWH(0, 455, 669, 41),
        type: ui.DisplayFeatureType.fold,
        state: ui.DisplayFeatureState.postureHalfOpened,
      ),
  ];
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull, reason: pose);
  final expected = switch (pose) {
    'book' => const Size(455, 669),
    'table' => const Size(669, 455),
    _ => _sizes[pose]!,
  };
  expect(tester.getSize(find.byType(Navigator).first), expected);
  expect(ScreenUtil().screenWidth, expected.width);
}

Future<void> _capture(WidgetTester tester, String name) async {
  if (!const bool.fromEnvironment('DUO_SCREENSHOTS')) return;
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_surface));
    final image = await boundary.toImage();
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('build/duo-preview/$name.png');
    await file.create(recursive: true);
    await file.writeAsBytes(png!.buffer.asUint8List());
    image.dispose();
  });
}

Future<void> _start(WidgetTester tester) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = _sizes['phone']!;
  addTearDown(tester.view.reset);
  await tester.runAsync(() async {
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    for (final font in ['Medium-7', 'Light-6']) {
      await (FontLoader(
        font,
      )..addFont(rootBundle.load('assets/fonts/Montserrat-$font.ttf'))).load();
    }
  });
  Get.put<TabNewsPageController>(SampleNewsController());
  await tester.pumpWidget(const RepaintBoundary(key: _surface, child: DuoPreview()));
  await tester.runAsync(() async {
    final context = tester.element(find.byType(TabButton).first);
    for (final asset in [
      ImageUtils.default_logo,
      ImageUtils.qr_code_icon,
      ImageUtils.qr_code_border,
      ImageUtils.tab_home,
      ImageUtils.tab_stores_normal,
      ImageUtils.tab_tea_normal,
      ImageUtils.tab_profile_normal,
      for (final badge in ['night-owl', 'weekend-player', 'legend', 'gear-up'])
        'assets/images/honours/$badge.png',
    ]) {
      await precacheImage(AssetImage(asset), context);
    }
  });
  await tester.pumpAndSettle();
}

Future<SampleBookingState> _openBooking(WidgetTester tester, bool chooseStore) async {
  await _start(tester);
  if (chooseStore) {
    await tester.tap(find.byType(TabButton).at(1));
  } else {
    Get.bottomSheet(const SampleBooking(chooseStore: false), isScrollControlled: true);
  }
  await tester.pumpAndSettle();
  return tester.state<SampleBookingState>(find.byType(SampleBooking));
}

void main() {
  setUp(() => Get.testMode = true);
  tearDown(() => Get.reset());

  test('only explicit dev137 selects the agreed test server', () async {
    final previous = app.packageInfo;
    addTearDown(() => app.packageInfo = previous);
    app.packageInfo = PackageInfo(
      appName: 'Demo',
      packageName: 'demo',
      version: '2.2.09',
      buildNumber: '2060',
    );
    for (final saved in [null, 'unknown', 'prod', 'dev137']) {
      SharedPreferences.setMockInitialValues({if (saved != null) StorageManager.kEnv: saved});
      StorageManager.sharedPreferences = await SharedPreferences.getInstance();
      expect(
        AppConfig.getBaseServer(),
        saved == 'dev137' ? 'http://146.56.192.175:8081' : AppConfig.prodServer,
      );
    }
  });

  test('flat fold and camera do not split content, keyboard respects the top pane', () {
    const size = Size(669, 951);
    const data = MediaQueryData(
      size: size,
      displayFeatures: [
        ui.DisplayFeature(
          bounds: Rect.fromLTWH(200, 0, 30, 22),
          type: ui.DisplayFeatureType.cutout,
          state: ui.DisplayFeatureState.unknown,
        ),
        ui.DisplayFeature(
          bounds: Rect.fromLTWH(0, 455, 669, 41),
          type: ui.DisplayFeatureType.fold,
          state: ui.DisplayFeatureState.postureFlat,
        ),
      ],
    );
    expect(AppViewport.contentBounds(data), Offset.zero & size);
    final half = data.copyWith(
      viewInsets: const EdgeInsets.only(bottom: 520),
      displayFeatures: [
        const ui.DisplayFeature(
          bounds: Rect.fromLTWH(0, 455, 669, 41),
          type: ui.DisplayFeatureType.fold,
          state: ui.DisplayFeatureState.postureHalfOpened,
        ),
      ],
    );
    expect(half.removeDisplayFeatures(AppViewport.contentBounds(half)).viewInsets.bottom, 24);
  });

  testWidgets('news and member code fit all preview sizes and return to home', (tester) async {
    await _start(tester);
    for (final pose in _sizes.keys) {
      await _resize(tester, pose);
      expect(find.byType(TabButton), findsNWidgets(4));
      await _capture(tester, 'home-$pose');
    }
    await tester.tap(find.byType(TabButton).last);
    await tester.pumpAndSettle();
    final scan = find.byWidgetPredicate((widget) => widget is TextButton);
    for (final pose in _sizes.keys) {
      await _resize(tester, pose);
      expect(find.byType(MemberCodeView), findsOneWidget);
      final qr = tester.getRect(find.byType(QrImageView));
      expect(qr.width, closeTo(qr.height, .1));
      expect(qr.width, inInclusiveRange(130, 210));
      expect(qr.bottom, lessThan(tester.getTopLeft(scan).dy));
      await _capture(tester, 'qr-$pose');
      expect(tester.getBottomLeft(scan).dy, lessThanOrEqualTo(ScreenUtil().screenHeight));
      await tester.pumpAndSettle();
      expect(scan.hitTestable(), findsOneWidget);
    }
    await tester.tap(find.byType(IconButton).first);
    await tester.pumpAndSettle();
    expect(find.byType(TabButton), findsNWidgets(4));
  });

  testWidgets('safe areas protect cancel and scan controls on short panes', (tester) async {
    await _start(tester);
    tester.view.padding = tester.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
    await _resize(tester, 'split');
    await tester.tap(find.byType(TabButton).at(1));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Cancel')).dy, greaterThanOrEqualTo(59));
    final state = tester.state<SampleBookingState>(find.byType(SampleBooking));
    state.selectStore.update(
      (store) => store!.name = 'SideQuest • A very long demonstration store name',
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TabButton).last);
    await _resize(tester, 'table');
    final scan = find.byWidgetPredicate((widget) => widget is TextButton);
    expect(tester.getBottomLeft(scan).dy, lessThanOrEqualTo(455));
  });

  for (final chooseStore in [true, false]) {
    testWidgets('booking retains edits, loads once, store picker=$chooseStore', (tester) async {
      final state = await _openBooking(tester, chooseStore);
      final date = state.time.value;
      await tester.enterText(find.byType(TextField), '07700 900456');
      tester.testTextInput.hide();
      FocusManager.instance.primaryFocus?.unfocus();
      for (final pose in [..._sizes.keys, 'phone']) {
        await _resize(tester, pose);
        expect(state.telephoneCtr.text, '07700 900456');
        expect(state.time.value, date);
        expect(state.players.value, 2);
        expect(find.text('Duo Room'), findsOneWidget);
        expect(find.text('2 hours'), findsOneWidget);
        expect(state.contactLoads, 1);
        expect(state.storeLoads, chooseStore ? 1 : 0);
        if (chooseStore) await _capture(tester, 'booking-$pose');
      }
      Get.back();
      await tester.pumpAndSettle();
    });

    testWidgets('booking stays editable while folding with keyboard, store picker=$chooseStore', (
      tester,
    ) async {
      final state = await _openBooking(tester, chooseStore);
      await tester.tap(find.text('Players'));
      await tester.pumpAndSettle();
      final phone = find.byType(TextField);
      final submit = find.byType(ColorfulButton);
      await tester.enterText(phone, '07700 900456');
      state.telephoneCtr.selection = const TextSelection.collapsed(offset: 6);
      final edit = state.telephoneCtr.value;
      const route = ['phone', 'outer', 'inner', 'book', 'table', 'split', 'inner', 'outer'];
      for (final pose in route) {
        final keyboard = pose == 'table' ? 520.0 : 290.0;
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        await _resize(tester, pose);
        expect(tester.state<SampleBookingState>(find.byType(SampleBooking)), same(state));
        expect(tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus, isTrue);
        expect(state.telephoneCtr.value, edit, reason: pose);
        expect(state.players.value, 1);
        expect(state.contactLoads, 1);
        expect(state.storeLoads, chooseStore ? 1 : 0);
        await tester.ensureVisible(submit);
        await tester.pumpAndSettle();
        expect(submit.hitTestable(), findsOneWidget, reason: pose);
        expect(tester.getBottomLeft(submit).dy, lessThanOrEqualTo(_sizes[pose]!.height - keyboard));
      }
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text('Offline • No order submitted'), findsOneWidget);
      await tester.ensureVisible(find.text('Cancel'));
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(SampleBooking), findsNothing);
    });
  }
}
