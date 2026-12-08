import 'stripe_config_model.dart';

class PayInfoModel {
  late String orderNo;
  late String customerId;
  late String clientSecret;
  late String ephemeralKeySecret;
  late bool applePay;
  late bool googlePay;
  StripeConfigModel? stripeConfig;
  String uk = "";
  String desc = "";

  bool insufficient = false;

  PayInfoModel();

  PayInfoModel.fromJson(Map<String, dynamic> json) {
    if (json['stripeConfig'] != null) {
      stripeConfig = StripeConfigModel.fromJson(json['stripeConfig']);
    }
    orderNo = json["orderNo"] == null ? "" : json["orderNo"];
    customerId = json["customerId"] == null ? "" : json["customerId"];
    clientSecret = json["clientSecret"] == null ? "" : json["clientSecret"];
    ephemeralKeySecret = json["ephemeralKeySecret"] == null
        ? ""
        : json["ephemeralKeySecret"];
    applePay = json["applePay"] == null ? false : json["applePay"];
    googlePay = json["googlePay"] == null ? false : json["googlePay"];
  }
}
