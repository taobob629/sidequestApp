import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sq_hub_app/api/pay_api.dart';
import 'package:sq_hub_app/api/wy_http.dart';
import 'package:sq_hub_app/controller/cart_controller.dart';
import 'package:sq_hub_app/model/pay_order_model.dart';
import 'package:sq_hub_app/ui/pages/pay/controller.dart';
import 'package:sq_hub_app/utils/storage_manager.dart';

class OfflinePaymentHttp extends Http {
  @override
  void init() {}
}

class PaymentTestCart extends CartController {
  @override
  void onReady() {}
}

void main() {
  const stripeChannel = MethodChannel(
    'flutter.stripe/payments',
    JSONMethodCodec(),
  );

  setUp(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    Get.testMode = true;
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    Get.put<CartController>(PaymentTestCart());
    debugDefaultTargetPlatformOverride = null;
    http = OfflinePaymentHttp();
    http.interceptors.clear();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(stripeChannel, null);
    Get.reset();
    debugDefaultTargetPlatformOverride = null;
  });

  test('removed native wallets are rejected before an HTTP request', () async {
    var requests = 0;
    http.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requests++;
          handler.reject(DioError(requestOptions: options));
        },
      ),
    );
    for (final type in [3, 4]) {
      await expectLater(
        PayApi.pay(PayOrderModel()..payType = type),
        throwsUnsupportedError,
      );
    }
    expect(requests, 0);
  });

  testWidgets('serializes payment initialization and recovers after failures', (
    tester,
  ) async {
    await tester.pumpWidget(
      GetMaterialApp(
        home: const Scaffold(body: Text('Payment test')),
        builder: FlutterSmartDialog.init(),
      ),
    );
    await tester.runAsync(() async {
      final calls = <MethodCall>[];
      var failInitialization = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(stripeChannel, (call) async {
            calls.add(call);
            if (call.method == 'initialise' && failInitialization) {
              throw PlatformException(code: 'initialization_failed');
            }
            if (call.method == 'initPaymentSheet') return [];
            if (call.method == 'presentPaymentSheet') {
              throw PlatformException(code: 'cancelled');
            }
            return null;
          });

      final requestStarted = Completer<void>();
      var requests = 0;
      RequestInterceptorHandler? pending;
      RequestOptions? pendingOptions;
      var response = <String, dynamic>{};
      http.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requests++;
            if (requests == 1) {
              pending = handler;
              pendingOptions = options;
              requestStarted.complete();
            } else {
              handler.resolve(
                Response(requestOptions: options, data: response),
              );
            }
          },
        ),
      );

      final first = PayPageController(payOrderModel: PayOrderModel());
      final second = PayPageController(payOrderModel: PayOrderModel());
      final payment = first.confirmPay();
      await requestStarted.future;
      await second.confirmPay();
      expect(requests, 1);
      expect(calls, isEmpty);

      // A missing configuration must never reuse the previous SDK key.
      pending!.resolve(
        Response(
          requestOptions: pendingOptions!,
          data: {'clientSecret': 'pi_first_secret_value'},
        ),
      );
      await payment;
      expect(calls, isEmpty);

      response = {
        'clientSecret': 'pi_test_secret_value',
        'customerId': 'cus_test',
        'ephemeralKeySecret': 'ek_test',
        'applePay': true,
        'googlePay': true,
        'stripeConfig': {
          'publishableKey': 'pk_test_pw',
          'merchantDisplayName': 'PW merchant',
          'merchantCountryCode': 'GB',
          'livemode': false,
        },
      };
      await second.confirmPay();
      expect(requests, 2);
      expect(calls.map((call) => call.method), [
        'initialise',
        'initPaymentSheet',
        'presentPaymentSheet',
      ]);
      expect(calls[0].arguments['publishableKey'], 'pk_test_pw');
      expect(calls[0].arguments['urlScheme'], 'flutterstripe');
      final parameters = calls[1].arguments['params'];
      expect(parameters['merchantDisplayName'], 'PW merchant');
      expect(parameters['googlePay']['testEnv'], isTrue);
      expect(parameters['returnURL'], 'flutterstripe://redirect');

      // Native failure/cancellation releases the guard for the next business.
      calls.clear();
      response['stripeConfig'] = {
        'publishableKey': 'pk_live_cafe',
        'merchantDisplayName': 'Cafe merchant',
        'merchantCountryCode': 'GB',
        'livemode': true,
      };
      failInitialization = true;
      await first.confirmPay();
      expect(requests, 3);
      expect(calls.map((call) => call.method), ['initialise']);
      calls.clear();
      failInitialization = false;
      await first.confirmPay();
      expect(requests, 4);
      expect(calls[0].arguments['publishableKey'], 'pk_live_cafe');
      expect(calls[1].arguments['params']['googlePay']['testEnv'], isFalse);
    });
    await tester.pump(const Duration(seconds: 5));
  });
}
