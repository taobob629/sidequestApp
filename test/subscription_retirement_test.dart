import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sq_hub_app/api/auth_api.dart';
import 'package:sq_hub_app/api/im_api.dart';
import 'package:sq_hub_app/api/profile_api.dart';
import 'package:sq_hub_app/api/wy_http.dart';
import 'package:sq_hub_app/utils/storage_manager.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const legacyKey = 'kPushToken';

  setUp(() {
    SharedPreferences.setMockInitialValues({
      legacyKey: 'old-subscription',
      StorageManager.kToken: 'active-session',
      StorageManager.kCart: 'saved-cart',
    });
  });

  test('upgrading clears only the retired subscription, including on restart', () async {
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'getTemporaryDirectory');
      return Directory.systemTemp.path;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    for (var launch = 0; launch < 2; launch++) {
      await StorageManager.init();
      final prefs = StorageManager.sharedPreferences;
      expect(prefs.containsKey(legacyKey), isFalse);
      expect(StorageManager.getToken(), 'active-session');
      expect(prefs.getString(StorageManager.kCart), 'saved-cart');
    }
  });

  test('login, profile and chat omit push identifiers even before cleanup', () async {
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    final requests = <RequestOptions>[];
    final original = http;
    addTearDown(() => http = original);
    http = Http();
    http.options.baseUrl = 'https://offline.invalid';
    http.interceptors
      ..clear()
      ..add(HeaderInterceptor())
      ..add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requests.add(options);
            handler.reject(DioError(requestOptions: options));
          },
        ),
      );

    final blocked = throwsA(isA<DioError>());
    await expectLater(AuthApi.signIn('demo@example.invalid', 'sample'), blocked);
    await expectLater(ProfileApi.getProfileInfo(), blocked);
    await expectLater(ImApi.login(), blocked);
    expect(requests.map((r) => r.path), [
      '/web/index/login',
      '/sideQuest/app/sq/user/memberInfo2',
      '/peiwan/app/tim/getSig',
    ]);
    expect(requests.first.data, {'username': 'demo@example.invalid', 'password': 'sample'});
    for (final request in requests) {
      expect(request.headers['X-Wanyoo-Token'], 'active-session');
      expect(request.headers, isNot(contains('pushToken')));
      expect(request.queryParameters, isNot(contains('pushToken')));
    }
  });
}
