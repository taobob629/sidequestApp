class PayType {
  static const BUY_GOODS = -1; //购买商品
  static const WB = 0; //网吧账户充值
  static const PW_RECHARGE = -2; //陪玩金币余额消费
  static const PAY_GIFTS = -3; //送礼物
  static const PW_TOP_UP = 2; //旧陪玩账户充值，App 已禁用
  static const PW_LEGACY_TOP_UP = 3; //旧陪玩充值类型，App 已禁用
  static const PW_BUBBLE_TEA_PAY = 4; //奶茶购买
}

class PayOrderModel {
  bool get isPlayWithTopUp =>
      type == PayType.PW_TOP_UP || type == PayType.PW_LEGACY_TOP_UP;

  /// 订单类型 -1商品 0网吧充值 >=5会员 -2陪玩消费 -3礼物 2/3旧陪玩充值（禁用）
  late int type = 0;
  // 0充值，1订阅
  late int flag = 0;

  // 地址id
  late int addressId = 0;

  // 商品总价格 充值金额
  late String goodsPrice = "0";

  // 快递费用
  late String freightPrice = "0";

  // 税费
  late String tax = "0";
  // 优惠券费用
  late String couponPrice = "0";
  // 优惠券码
  late String couponCode = "";
  // 支付方式 1 Stripe 卡支付 2 余额/陪玩金币
  late int payType = 1;
  // 商品快照
  late String orderShot = "";
  // 购买的会员时长 0 月 1 年
  late int phrase = 0;
  //优惠券ID
  late int couponId = 0;
  late int chargeid = 0; //金币兑换规则id

  //陪玩使用
  late int svctm = 0;
  late String liveuid = "";
  late String skillid = "";
  late int nums = 1;
  late String des = "";
  late String serviceItemId = "";
  late String code = "";
  late String orderId = "";

  late String totalAmount = "0";

  ///送礼物 receiverId,id,postId,nums
  late String liveId = "";
  late String giftId = "";
  late String postId = "";
  late String uid = "";
  late int source = 0;

  List<dynamic> preOrdersBos = [];

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> json = new Map<String, dynamic>();
    json['type'] = type;
    json['tax'] = tax;
    json['couponPrice'] = couponPrice;
    json['couponCode'] = couponCode;
    json['payType'] = payType;
    json['orderShot'] = orderShot;
    json['phrase'] = phrase;
    json['couponId'] = couponId;
    json['chargeid'] = chargeid;
    json['svctm'] = svctm;
    json['liveuid'] = liveuid;
    json['skillid'] = skillid;
    json['nums'] = nums;
    json['des'] = des;
    json['serviceItemId'] = serviceItemId;
    json["preOrdersBos"] = preOrdersBos;
    json['code'] = code;
    json['totalAmount'] = totalAmount;
    json['addressId'] = addressId;
    json['goodsPrice'] = goodsPrice;
    json['freightPrice'] = freightPrice;
    return json;
  }

  @override
  String toString() {
    return 'PayOrderModel{type: $type, addressId: $addressId, goodsPrice: $goodsPrice, freightPrice: $freightPrice, tax: $tax, couponPrice: $couponPrice, couponCode: $couponCode, payType: $payType, orderShot: $orderShot, phrase: $phrase, couponId: $couponId, chargeid: $chargeid, svctm: $svctm, liveuid: $liveuid, skillid: $skillid, nums: $nums, des: $des, serviceItemId: $serviceItemId, code: $code, totalAmount: $totalAmount}';
  }
}

class OrderPriceModel {
  late String deliveryFee = "0";
  late String discount = "0";
  late String total = "0";
  late String tax = "0";

  OrderPriceModel();

  OrderPriceModel.fromJson(Map<String, dynamic> json) {
    deliveryFee = json["deliveryFee"];
    discount = json["discount"];
    total = json["total"];
    tax = json["tax"];
  }
}
