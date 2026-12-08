class StripeConfigModel {
  final String publishableKey;
  final String merchantDisplayName;
  final String merchantCountryCode;
  final bool livemode;

  StripeConfigModel._(
    this.publishableKey,
    this.merchantDisplayName,
    this.merchantCountryCode,
    this.livemode,
  );

  factory StripeConfigModel.fromJson(dynamic json) {
    if (json is! Map ||
        json['publishableKey'] is! String ||
        json['merchantDisplayName'] is! String ||
        json['merchantCountryCode'] is! String ||
        json['livemode'] is! bool) {
      throw const FormatException('Invalid Stripe payment configuration');
    }
    final key = json['publishableKey'] as String;
    final name = json['merchantDisplayName'] as String;
    final country = json['merchantCountryCode'] as String;
    final live = json['livemode'] as bool;
    final mode = live ? 'live' : 'test';
    if (!RegExp('^pk_${mode}_[A-Za-z0-9]+\$').hasMatch(key) ||
        name.trim().isEmpty ||
        name.length > 80 ||
        !RegExp(r'^[A-Z]{2}$').hasMatch(country)) {
      throw const FormatException('Invalid Stripe payment configuration');
    }
    return StripeConfigModel._(key, name, country, live);
  }
}
