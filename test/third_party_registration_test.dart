import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sq_hub_app/api/wy_http.dart';
import 'package:sq_hub_app/controller/user_controller.dart';
import 'package:sq_hub_app/model/login_model.dart';
import 'package:sq_hub_app/ui/pages/login/login_page.dart';
import 'package:sq_hub_app/ui/pages/login/third_party_profile/third_party_profile_controller.dart';
import 'package:sq_hub_app/ui/pages/login/welcome/new_user_welcome_page.dart';
import 'package:sq_hub_app/utils/login_flag.dart';
import 'package:sq_hub_app/utils/storage_manager.dart';

class TestUserController extends UserController {
  int profileRedirects = 0;
  String? profileEmail;

  @override
  void onReady() {}

  @override
  void onClose() {}

  @override
  Future<void> updateInfo() async {}

  @override
  Future<void> openThirdPartyProfile(String provider, String? email) async {
    profileRedirects++;
    profileEmail = email;
  }
}

class OfflineHttp extends Http {
  @override
  void init() {}
}

class StubResponseAdapter implements HttpClientAdapter {
  StubResponseAdapter(this.data);

  final Map<String, dynamic> data;
  int requests = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<dynamic>? cancelFuture,
  ) async {
    requests++;
    return ResponseBody.fromString(
      jsonEncode(data),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

LoginModel session({
  bool pending = false,
  String provider = LoginFlag.google,
}) => LoginModel.fromJson({
  'token': 'test-registration-token',
  'login': provider,
  'validate': 0,
  'needsProfileCompletion': pending,
  'gotoLogin2': pending,
  'user': {
    'id': 602020,
    'email': 'member@example.com',
    'memberCode': 'UK2026619693',
  },
});

Future<void> mountApp(WidgetTester tester) => tester.pumpWidget(
  GetMaterialApp(
    home: const Scaffold(body: Text('Current page')),
    builder: FlutterSmartDialog.init(),
  ),
);

void main() {
  late TestUserController user;

  setUp(() async {
    Get.testMode = true;
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    user = TestUserController();
    Get.put<UserController>(user);
  });

  tearDown(() {
    Get.reset();
  });

  for (final provider in [LoginFlag.google, LoginFlag.ios]) {
    testWidgets('$provider pending account is not an active member', (
      tester,
    ) async {
      await mountApp(tester);
      user.user.value.id = 99;
      var loginCallbackCalled = false;

      final completed = await user.setLocalInfo(
        session(pending: true, provider: provider),
        (_) => loginCallbackCalled = true,
        loginFlag: provider,
      );

      expect(completed, isFalse);
      expect(loginCallbackCalled, isFalse);
      expect(user.user.value.id, 0);
      expect(StorageManager.getUser().id, 0);
      expect(StorageManager.getToken(), 'test-registration-token');
      expect(StorageManager.getThirdPartyProfilePending(), isTrue);
      expect(user.profileRedirects, 1);
      expect(user.profileEmail, 'member@example.com');
    });
  }

  testWidgets('pending account cannot close login or access member actions', (
    tester,
  ) async {
    await mountApp(tester);
    await StorageManager.setThirdPartyProfilePending(true);
    await StorageManager.setAccount('member@example.com');
    user.user.value.id = 602020;
    var memberActionCalled = false;

    user.checkLogin(() => memberActionCalled = true);
    LoginPageController().returnToMainPage();

    expect(memberActionCalled, isFalse);
    expect(user.profileRedirects, 2);
    expect(user.profileEmail, 'member@example.com');
    expect(StorageManager.getThirdPartyProfilePending(), isTrue);
  });

  testWidgets('canceling profile completion signs out the pending account', (
    tester,
  ) async {
    await mountApp(tester);
    await StorageManager.setThirdPartyProfilePending(true);
    await StorageManager.setToken('test-registration-token');
    user.user.value.id = 602020;

    ThirdPartyProfileController().backToLogin();

    expect(user.user.value.id, 0);
    expect(StorageManager.getToken(), isEmpty);
    expect(StorageManager.getThirdPartyProfilePending(), isFalse);
  });

  testWidgets('session restore honors the legacy pending flag', (tester) async {
    await mountApp(tester);
    await StorageManager.setToken('test-registration-token');
    user.user.value.id = 602020;
    final adapter = StubResponseAdapter({
      'code': 200,
      'data': {
        'token': 'test-registration-token',
        'login': LoginFlag.google,
        'needsProfileCompletion': false,
        'gotoLogin2': true,
        'user': {'id': 602020, 'email': 'member@example.com'},
      },
    });
    http = OfflineHttp();
    http.interceptors.clear();
    http.interceptors.add(ApiInterceptor());
    http.httpClientAdapter = adapter;

    await tester.runAsync(() => user.switchLogin());

    expect(adapter.requests, 1);
    expect(user.profileRedirects, 1);
    expect(user.user.value.id, 0);
    expect(StorageManager.getThirdPartyProfilePending(), isTrue);
    http.close();
  });

  testWidgets(
    'server error cannot complete registration or open the welcome page',
    (tester) async {
      await mountApp(tester);
      await StorageManager.setThirdPartyProfilePending(true);
      await StorageManager.setToken('test-registration-token');
      final adapter = StubResponseAdapter({
        'code': 500,
        'msg': 'Profile could not be saved',
      });
      http = OfflineHttp();
      http.interceptors.clear();
      http.interceptors.add(ApiInterceptor());
      http.httpClientAdapter = adapter;
      final profile = ThirdPartyProfileController()
        ..providerEmail = 'member@example.com'
        ..nickNameController.text = 'Member'
        ..phoneController.text = '7700900123'
        ..gender.value = '2'
        ..birthday.value = DateTime(2000, 1, 1)
        ..passwordController.text = 'test-password'
        ..paymentPinController.text = '012345';

      await tester.runAsync(() => profile.submit());
      await tester.pump(const Duration(seconds: 4));

      expect(adapter.requests, 1);
      expect(find.byType(NewUserWelcomePage), findsNothing);
      expect(user.user.value.id, 0);
      expect(StorageManager.getThirdPartyProfilePending(), isTrue);
      expect(StorageManager.getToken(), 'test-registration-token');
      http.close();
      profile.onClose();
    },
  );

  testWidgets(
    'completed account clears pending status and permits member access',
    (tester) async {
      await mountApp(tester);
      await StorageManager.setThirdPartyProfilePending(true);
      var loginCallbackCalled = false;

      final completed = await user.setLocalInfo(
        session(),
        (_) => loginCallbackCalled = true,
        loginFlag: LoginFlag.google,
      );
      var memberActionCalled = false;
      user.checkLogin(() => memberActionCalled = true);

      expect(completed, isTrue);
      expect(loginCallbackCalled, isTrue);
      expect(memberActionCalled, isTrue);
      expect(StorageManager.getThirdPartyProfilePending(), isFalse);
      expect(user.user.value.id, 602020);
      expect(user.profileRedirects, 0);
    },
  );

  testWidgets('existing members still reach the secondary verification flow', (
    tester,
  ) async {
    await mountApp(tester);
    var callbackCalled = false;
    final legacyLogin = LoginModel.fromJson({
      'token': 'test-legacy-token',
      'validate': 1,
      'Secondary': 1,
    });

    final completed = await user.setLocalInfo(
      legacyLogin,
      (_) => callbackCalled = true,
      loginFlag: LoginFlag.password,
    );

    expect(completed, isFalse);
    expect(callbackCalled, isTrue);
    expect(user.profileRedirects, 0);
  });
}
