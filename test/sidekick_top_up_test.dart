import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sq_hub_app/api/pay_api.dart';
import 'package:sq_hub_app/api/wy_http.dart';
import 'package:sq_hub_app/controller/cart_controller.dart';
import 'package:sq_hub_app/controller/user_controller.dart';
import 'package:sq_hub_app/model/pay_order_model.dart';
import 'package:sq_hub_app/model/profile_model.dart';
import 'package:sq_hub_app/ui/pages/pay/controller.dart';
import 'package:sq_hub_app/ui/pages/playwith/balance/play_balance_child.dart';
import 'package:sq_hub_app/utils/storage_manager.dart';

class TopUpTestHttp extends Http {
  @override
  void init() {}
}

class TopUpTestCart extends CartController {
  @override
  void onReady() {}
}

class TopUpTestUser extends UserController {
  @override
  void onReady() {}
}

void main() {
  setUp(() async {
    Get.testMode = true;
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    Get.put<CartController>(TopUpTestCart());
    debugDefaultTargetPlatformOverride = null;
    Get.put<UserController>(
      TopUpTestUser()
        ..userProfile = (ProfileModel()
          ..coin = 123
          ..diamond = '45'),
    );
    http = TopUpTestHttp();
    http.interceptors.clear();
  });

  tearDown(() => Get.reset());

  test(
    'all historical SideKick top-ups stop before any payment request',
    () async {
      var requests = 0;
      http.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requests++;
            handler.reject(DioError(requestOptions: options));
          },
        ),
      );
      for (final type in [PayType.PW_TOP_UP, PayType.PW_LEGACY_TOP_UP]) {
        for (final method in [1, 2, 7]) {
          await expectLater(
            PayApi.pay(
              PayOrderModel()
                ..type = type
                ..payType = method,
            ),
            throwsUnsupportedError,
          );
        }
      }
      expect(requests, 0);
    },
  );

  test(
    'store top-ups and SideKick balance consumption keep their routes',
    () async {
      final requests = <RequestOptions>[];
      http.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requests.add(options);
            handler.resolve(
              Response(
                requestOptions: options,
                data: options.path == '/app/order/stripe/charge'
                    ? {'orderNo': 'storeTopUp'}
                    : -1,
              ),
            );
          },
        ),
      );
      final store = await PayApi.pay(PayOrderModel()..type = PayType.WB);
      final play = await PayApi.pay(
        PayOrderModel()
          ..type = PayType.PW_RECHARGE
          ..payType = 2,
      );
      expect(store.orderNo, 'storeTopUp');
      expect(play.insufficient, isTrue);
      expect(requests.map((request) => request.path), [
        '/app/order/stripe/charge',
        '/peiwan/app/new/orders/setMulitOrder',
      ]);
    },
  );

  testWidgets('wallet shows existing balances without a recharge form', (
    tester,
  ) async {
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (context, child) => GetMaterialApp(home: PlayBalanceChild()),
      ),
    );
    await tester.pump();
    expect(find.text('Coin'), findsOneWidget);
    expect(find.text('Diamond'), findsOneWidget);
    expect(find.text('123'), findsOneWidget);
    expect(find.text('45'), findsOneWidget);
    expect(find.text('Recharge'), findsNothing);
    expect(find.text('CONFIRM'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(Get.isRegistered<WalletBalancePageController>(), isFalse);
  });

  testWidgets('direct legacy payment calls cannot start a new top-up', (
    tester,
  ) async {
    await tester.pumpWidget(
      GetMaterialApp(
        home: const Scaffold(),
        builder: FlutterSmartDialog.init(),
      ),
    );
    var requests = 0;
    http.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requests++;
          handler.reject(DioError(requestOptions: options));
        },
      ),
    );
    final controller = PayPageController(
      payOrderModel: PayOrderModel()..type = PayType.PW_TOP_UP,
    );
    await controller.confirmPay();
    controller.inAppPay();
    expect(requests, 0);
    SmartDialog.dismiss(status: SmartStatus.allToast);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
  });
}
