import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sq_hub_app/api/badge_api.dart';
import 'package:sq_hub_app/api/wy_http.dart';
import 'package:sq_hub_app/config/lang/en_US.dart';
import 'package:sq_hub_app/config/lang/zh_CN.dart';
import 'package:sq_hub_app/controller/user_controller.dart';
import 'package:sq_hub_app/model/achievement_badge.dart';
import 'package:sq_hub_app/model/profile_model.dart';
import 'package:sq_hub_app/ui/pages/profile/badges/badge_collection_page.dart';
import 'package:sq_hub_app/ui/pages/profile/my_profile/my_profile_page_v2.dart';
import 'package:sq_hub_app/utils/storage_manager.dart';

class _Http extends Http {
  @override
  void init() {}
}

class _User extends UserController {
  @override
  void onReady() {}
}

class _Translations extends Translations {
  @override
  Map<String, Map<String, String>> get keys => {'en_US': en_US, 'zh_CN': zh_CN};
}

Map<String, dynamic> _records() => {
  'complete': true,
  'awards': <dynamic>[
    {'badgeId': 'first-quest', 'awardedAt': '2026-12-02T23:30:00Z'},
    {'badgeId': 'gear-up', 'awardedAt': '2026-12-04T10:00:00Z'},
    {
      'badgeId': 'valorant',
      'month': '2026-11',
      'rank': 2,
      'awardedAt': '2026-12-01T00:00:00Z',
    },
  ],
};

Map<String, dynamic> _dynamicRecords({bool earned = false}) => {
  ..._records(),
  'definitions': [
    for (final badge in achievementBadges)
      {
        'code': badge.id,
        'nameEn': badge.name,
        'descriptionEn': badge.description,
        'kind': badge.monthly ? 'MONTHLY_GAME' : 'ACHIEVEMENT',
        'artworkKey': badge.id,
      },
    {
      'code': 'event-champion',
      'nameEn': 'Event Champion',
      'nameZh': '活动冠军',
      'descriptionEn': 'Win the venue event.',
      'descriptionZh': '赢得门店活动。',
      'kind': 'ACHIEVEMENT',
      'artworkKey': 'https://example.invalid/event.png',
      'imageUrl': 'https://example.invalid/event.png',
      'countingStartDate': '2026-12-09',
    },
  ],
  if (earned)
    'awards': [
      ..._records()['awards'],
      {'badgeId': 'event-champion', 'awardedAt': '2026-12-09T01:00:00Z'},
    ],
};

Future<void> _pump(
  WidgetTester tester,
  Future<BadgeSnapshot> Function() load, {
  Size size = const Size(390, 844),
  double scale = 1,
  Locale locale = const Locale('en', 'US'),
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('capture'),
      child: GetMaterialApp(
        debugShowCheckedModeBanner: false,
        translations: _Translations(),
        locale: locale,
        supportedLocales: const [Locale('en', 'US'), Locale('zh', 'CN')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: ThemeData(
          fontFamily: 'Medium-7',
          fontFamilyFallback: const ['BadgeCjk'],
          useMaterial3: false,
        ),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: const Scaffold(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  Get.to(
    () => BadgeCollectionPage(load: load),
    transition: Transition.noTransition,
  );
  await tester.pumpAndSettle();
  if (const bool.fromEnvironment('BADGE_SCREENSHOTS')) {
    await tester.runAsync(() async {
      final context = tester.element(find.byType(BadgeCollectionPage));
      for (final badge in achievementBadges) {
        await precacheImage(AssetImage(badge.asset!), context);
      }
    });
  }
  await tester.pumpAndSettle();
}

Future<void> _capture(WidgetTester tester, String name) async {
  if (!const bool.fromEnvironment('BADGE_SCREENSHOTS')) return;
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('capture')),
    );
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('build/badge-preview/$name.png')
        .create(recursive: true)
        .then((file) => file.writeAsBytes(bytes!.buffer.asUint8List()));
    image.dispose();
  });
}

void main() {
  setUp(() async {
    Get.testMode = true;
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
  });
  tearDown(() => Get.reset());

  test(
    'normalizes duplicates and ignores invalid or unknown award records',
    () {
      final json = _records();
      (json['awards'] as List).addAll([
        {'badgeId': 'valorant', 'month': '2026-11', 'rank': 1},
        {'badgeId': 'valorant', 'month': '2026-11', 'rank': 3},
        {'badgeId': 'valorant', 'month': '2026-10', 'rank': 3},
        {'badgeId': 'valorant', 'month': '2026-13', 'rank': 1},
        {'badgeId': 'regular', 'awardedAt': '2026-02-30'},
        {'badgeId': 'regular', 'awardedAt': '2026-12-01T99:00:00Z'},
        {'badgeId': 'regular', 'awardedAt': '2026-12-01T12:00:00'},
        {'badgeId': 'first-quest', 'awardedAt': '2026-12-02T23:30:00Z'},
        {'badgeId': 'unknown', 'awardedAt': '2026-12-02'},
      ]);
      final snapshot = BadgeSnapshot.fromJson(json);
      expect(snapshot.earnedCount, 3);
      expect(snapshot.awards, hasLength(4));
      expect(snapshot.awardsFor('valorant').first.rank, 1);
      expect(snapshot.awardsFor('regular'), isEmpty);
      expect(achievementBadges.map((b) => b.id).toSet(), hasLength(17));
    },
  );

  test('requires a complete snapshot and uses bounded server definitions', () {
    expect(() => BadgeSnapshot.fromJson({'awards': []}), throwsFormatException);
    expect(() => BadgeSnapshot.fromJson({'code': 401}), throwsFormatException);
    expect(BadgeSnapshot.fromJson({'available': false}).available, isFalse);
    final snapshot = BadgeSnapshot.fromJson({
      ..._records(),
      'definitions': [
        {
          'code': 'first-quest',
          'nameEn': 'Updated title',
          'descriptionEn': 'Updated rule',
        },
        {'code': 'regular', 'nameEn': 'x' * 101, 'descriptionEn': ''},
      ],
    });
    expect(snapshot.nameFor(achievementBadges.first), 'Updated title');
    expect(snapshot.descriptionFor(achievementBadges.first), 'Updated rule');
    expect(snapshot.nameFor(achievementBadges[1]), 'Regular');
  });

  test(
    'server catalogue includes new badge identities, images and Chinese copy',
    () {
      final snapshot = BadgeSnapshot.fromJson(_dynamicRecords(earned: true));
      expect(snapshot.badges, hasLength(18));
      expect(snapshot.earnedCount, 4);
      final badge = snapshot.badges.last;
      expect(badge.id, 'event-champion');
      expect(badge.asset, isNull);
      expect(badge.imageUrl, 'https://example.invalid/event.png');
      expect(snapshot.nameFor(badge, chinese: true), '活动冠军');
      expect(snapshot.descriptionFor(badge, chinese: true), '赢得门店活动。');
      expect(snapshot.countingStartFor(badge), DateTime(2026, 12, 9));
      expect(snapshot.awardsFor(badge.id), hasLength(1));
    },
  );

  test(
    'server catalogue owns empty lists, order and new monthly award identities',
    () {
      final empty = BadgeSnapshot.fromJson({..._records(), 'definitions': []});
      expect(empty.badges, isEmpty);
      expect(empty.earnedCount, 0);
      final snapshot = BadgeSnapshot.fromJson({
        'complete': true,
        'definitions': [
          {
            'code': 'new-monthly-game',
            'nameEn': 'New game',
            'kind': 'MONTHLY_GAME',
            'artworkKey': 'valorant',
          },
        ],
        'awards': [
          {'badgeId': 'new-monthly-game', 'month': '2026-11', 'rank': 2},
          {'badgeId': 'new-monthly-game', 'month': '2026-11', 'rank': 1},
          {'badgeId': 'new-monthly-game', 'month': '2026-10', 'rank': 3},
        ],
      });
      expect(snapshot.badges, hasLength(1));
      expect(snapshot.badges.single.monthly, isTrue);
      expect(snapshot.badges.single.asset, endsWith('/valorant.png'));
      expect(snapshot.earnedCount, 1);
      expect(snapshot.awards, hasLength(2));
      expect(snapshot.awards.first.rank, 1);
    },
  );

  test(
    'invalid definitions fail visibly and unsafe image addresses are ignored',
    () {
      expect(
        () => BadgeSnapshot.fromJson({..._records(), 'definitions': 'bad'}),
        throwsFormatException,
      );
      expect(
        () => BadgeSnapshot.fromJson({
          ..._records(),
          'definitions': [
            {'code': '../bad', 'nameEn': 'Bad'},
          ],
        }),
        throwsFormatException,
      );
      for (final url in [
        'javascript:alert(1)',
        'file:///tmp/image.png',
        'http://example.com/image.png',
        'https://user:pass@example.com/image.png',
        'https://example.com/image.svg',
        '/profile/../secret.png',
      ]) {
        final snapshot = BadgeSnapshot.fromJson({
          'complete': true,
          'awards': [],
          'definitions': [
            {'code': 'new-badge', 'nameEn': 'New', 'imageUrl': url},
          ],
        }, baseUrl: 'https://sidequesthub.com:8081');
        expect(snapshot.badges.single.imageUrl, isNull, reason: url);
      }
      final snapshot = BadgeSnapshot.fromJson({
        'complete': true,
        'awards': [],
        'definitions': [
          {
            'code': 'new-badge',
            'nameEn': 'New',
            'imageUrl': '/profile/new.png',
          },
        ],
      }, baseUrl: 'https://sidequesthub.com:8081');
      expect(
        snapshot.badges.single.imageUrl,
        'https://sidequesthub.com:8081/profile/new.png',
      );
      expect(snapshot.countingStartFor(snapshot.badges.single), isNull);
    },
  );

  test(
    'API requests only the signed-in member and rejects switched accounts',
    () async {
      final user = Get.put<UserController>(
        _User()..userProfile = (ProfileModel()..memberId = 123),
      );
      await StorageManager.setToken('badge-test-token');
      http = _Http()..interceptors.clear();
      var requests = 0;
      http.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requests++;
            expect(options.path, '/web/client/honours');
            expect(options.data, {'memberId': 123});
            if (requests == 2)
              user.userProfile = (ProfileModel()..memberId = 456);
            handler.resolve(
              Response(requestOptions: options, data: _records()),
            );
          },
        ),
      );
      expect((await BadgeApi.collection()).earnedCount, 3);
      await expectLater(BadgeApi.collection(), throwsStateError);
      user.userProfile = ProfileModel();
      await expectLater(BadgeApi.collection(), throwsStateError);
      expect(requests, 2);
    },
  );

  testWidgets('three columns, earned filter and earned/locked details work', (
    tester,
  ) async {
    final font = FontLoader('Medium-7')
      ..addFont(rootBundle.load('assets/fonts/Montserrat-Medium-7.ttf'));
    await tester.runAsync(() => font.load());
    if (const bool.fromEnvironment('BADGE_SCREENSHOTS')) {
      await tester.runAsync(() async {
        await (FontLoader(
          'MaterialIcons',
        )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
        final chineseFont = File('C:/Windows/Fonts/msyh.ttc');
        if (await chineseFont.exists()) {
          final bytes = await chineseFont.readAsBytes();
          await (FontLoader(
            'BadgeCjk',
          )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
        }
      });
    }
    await _pump(tester, () async => BadgeSnapshot.fromJson(_records()));
    final first = find.byKey(const ValueKey('badge-first-quest'));
    final gear = find.byKey(const ValueKey('badge-gear-up'));
    final game = find.byKey(const ValueKey('badge-valorant'));
    expect(tester.getTopLeft(first).dy, tester.getTopLeft(gear).dy);
    expect(tester.getTopLeft(first).dy, tester.getTopLeft(game).dy);
    expect(tester.getTopLeft(first).dx, lessThan(tester.getTopLeft(gear).dx));
    expect(tester.getTopLeft(gear).dx, lessThan(tester.getTopLeft(game).dx));
    expect(find.text('3 of 17 earned'), findsOneWidget);
    await _capture(tester, 'collection-390');
    await tester.tap(find.byKey(const ValueKey('badge-regular')));
    await tester.pumpAndSettle();
    expect(find.text('Not earned yet'), findsOneWidget);
    expect(find.text(achievementBadges[1].description), findsOneWidget);
    await _capture(tester, 'locked-detail-390');
    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Earned 3'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('badge-regular')), findsNothing);
    await tester.tap(game);
    await tester.pumpAndSettle();
    expect(find.text('November 2026 · Rank 2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'failed load retries; empty earned filter and refresh stay usable',
    (tester) async {
      var calls = 0;
      await _pump(tester, () async {
        if (calls++ == 0) throw StateError('offline');
        return const BadgeSnapshot();
      });
      expect(find.text('Badges could not be loaded.'), findsOneWidget);
      expect(find.text('0 of 17 earned'), findsNothing);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('0 of 17 earned'), findsOneWidget);
      await tester.tap(find.text('Earned 0'));
      await tester.pumpAndSettle();
      expect(find.text('Your collection starts here.'), findsOneWidget);
      unawaited(
        tester
            .state<RefreshIndicatorState>(find.byType(RefreshIndicator))
            .show(),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Show all badges'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('badge-first-quest')), findsOneWidget);
    },
  );

  testWidgets('a late failed refresh cannot replace a newer snapshot', (
    tester,
  ) async {
    final slow = Completer<BadgeSnapshot>();
    var calls = 0;
    await _pump(tester, () {
      calls++;
      if (calls == 2) return slow.future;
      return Future.value(const BadgeSnapshot());
    });
    final refresh = tester.widget<RefreshIndicator>(
      find.byType(RefreshIndicator),
    );
    final older = refresh.onRefresh();
    await refresh.onRefresh();
    slow.completeError(StateError('older request failed'));
    await older;
    await tester.pumpAndSettle();
    expect(find.text('0 of 17 earned'), findsOneWidget);
    expect(find.text('Badges could not be loaded.'), findsNothing);
  });

  testWidgets('unavailable records do not label badges locked', (tester) async {
    await _pump(tester, () async => const BadgeSnapshot(available: false));
    expect(find.text('Badge records are not available yet.'), findsOneWidget);
    expect(find.text('Locked'), findsNothing);
  });

  testWidgets(
    'refresh discovers a new server badge without an App catalogue change',
    (tester) async {
      var added = false;
      await _pump(
        tester,
        () async =>
            BadgeSnapshot.fromJson(added ? _dynamicRecords() : _records()),
      );
      expect(find.text('All 17'), findsOneWidget);
      added = true;
      unawaited(
        tester
            .state<RefreshIndicatorState>(find.byType(RefreshIndicator))
            .show(),
      );
      await tester.pumpAndSettle();
      expect(find.text('All 18'), findsOneWidget);
      expect(find.text('3 of 18 earned'), findsOneWidget);
      final newBadge = find.byKey(const ValueKey('badge-event-champion'));
      await tester.scrollUntilVisible(newBadge, 300);
      await tester.pumpAndSettle();
      await tester.tap(newBadge);
      await tester.pumpAndSettle();
      expect(find.text('Win the venue event.'), findsOneWidget);
      expect(find.text('Not earned yet'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'empty server catalogue never presents the bundled seventeen as current',
    (tester) async {
      await _pump(
        tester,
        () async => BadgeSnapshot.fromJson({
          'complete': true,
          'awards': [],
          'definitions': [],
        }),
      );
      expect(find.text('All 0'), findsOneWidget);
      expect(find.text('No badges are available yet.'), findsOneWidget);
      expect(find.byKey(const ValueKey('badge-first-quest')), findsNothing);
    },
  );

  testWidgets('small Chinese screen and large fonts do not overflow', (
    tester,
  ) async {
    await _pump(
      tester,
      () async => BadgeSnapshot.fromJson(_records()),
      size: const Size(320, 720),
      scale: 1.4,
      locale: const Locale('zh', 'CN'),
    );
    expect(find.text('我的徽章'), findsOneWidget);
    await _capture(tester, 'collection-320-zh');
    await tester.tap(find.byKey(const ValueKey('badge-first-quest')));
    await tester.pumpAndSettle();
    expect(find.text('获得条件'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'active V2 profile replaces Notifications with a working badge entry',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Get.put<UserController>(_User()..user.value.id = 123);
      await tester.runAsync(() async {
        for (final font in {
          'Light-6': 'Montserrat-Light-6.ttf',
          'Medium-7': 'Montserrat-Medium-7.ttf',
          'Black-2': 'Montserrat-Black-2.ttf',
        }.entries) {
          await (FontLoader(
            font.key,
          )..addFont(rootBundle.load('assets/fonts/${font.value}'))).load();
        }
      });
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(375, 812),
          minTextAdapt: true,
          builder: (context, child) => GetMaterialApp(
            locale: const Locale('en', 'US'),
            theme: ThemeData(fontFamily: 'Light-6'),
            home: MyProfilePageV2(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(find.text('Notifications'), findsNothing);
      expect(find.text('Badges'), findsOneWidget);
      await tester.tap(find.text('Badges'));
      await tester.pumpAndSettle();
      expect(find.byType(BadgeCollectionPage), findsOneWidget);
      // A stale profile without a token is rejected by the real collection loader.
      expect(find.text('Badges could not be loaded.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
