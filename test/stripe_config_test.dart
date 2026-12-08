import 'package:flutter_test/flutter_test.dart';
import 'package:sq_hub_app/model/pay_info_model.dart';
import 'package:sq_hub_app/model/stripe_config_model.dart';

void main() {
  Map<String, dynamic> config({bool live = true, String business = 'cafe'}) => {
    'publishableKey': 'pk_${live ? 'live' : 'test'}_$business',
    'merchantDisplayName': 'Sidequest Hub',
    'merchantCountryCode': 'GB',
    'livemode': live,
  };

  test('each payment uses the key and environment in its own response', () {
    final cafe = PayInfoModel.fromJson({
      'stripeConfig': config(),
      'clientSecret': 'cafePaymentSecret',
      'applePay': true,
      'googlePay': false,
    });
    final pw = PayInfoModel.fromJson({
      'stripeConfig': config(live: false, business: 'pw'),
      'clientSecret': 'pwPaymentSecret',
    });
    expect(cafe.stripeConfig!.publishableKey, 'pk_live_cafe');
    expect(cafe.stripeConfig!.livemode, isTrue);
    expect(cafe.clientSecret, 'cafePaymentSecret');
    expect(cafe.applePay, isTrue);
    expect(cafe.googlePay, isFalse);
    expect(pw.stripeConfig!.publishableKey, 'pk_test_pw');
    expect(pw.stripeConfig!.livemode, isFalse);
    expect(pw.clientSecret, 'pwPaymentSecret');
    expect(cafe.stripeConfig!.publishableKey, 'pk_live_cafe');
  });

  test('non Stripe responses do not require payment configuration', () {
    expect(
      PayInfoModel.fromJson({'orderNo': 'balanceOrder'}).stripeConfig,
      isNull,
    );
  });

  test(
    'rejects secret keys, wrong environments and malformed configuration',
    () {
      final invalid = <dynamic>[
        null,
        'invalid',
        {},
        {...config(), 'publishableKey': 'sk_live_secret'},
        {...config(), 'publishableKey': 'pk_test_other'},
        {...config(), 'publishableKey': 'pk_live_ok\n'},
        {...config(), 'livemode': 'true'},
        {...config(), 'merchantDisplayName': ' '},
        {...config(), 'merchantCountryCode': 'United Kingdom'},
      ];
      for (final value in invalid) {
        expect(() => StripeConfigModel.fromJson(value), throwsFormatException);
      }
      expect(
        () => PayInfoModel.fromJson({'stripeConfig': {}}),
        throwsFormatException,
      );
    },
  );
}
