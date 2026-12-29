import UIKit
import Flutter
#if SQ_DUO_PREVIEW && targetEnvironment(simulator)
import ai_barcode
#endif

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, FlutterStreamHandler {

  var eventSink: FlutterEventSink?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
      UNUserNotificationCenter.current().delegate = self
      return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
        #if SQ_DUO_PREVIEW && targetEnvironment(simulator)
        // Push plugins may initialize during registration, before Dart runs.
        if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "AiBarcodePlugin") {
            AiBarcodePlugin.register(with: registrar)
        }
        #else
        GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
        #endif
        let messenger = engineBridge.applicationRegistrar.messenger()
        let eventChannel = FlutterEventChannel(
            name: "uk.co.wanyoo.wy.event.msg",
            binaryMessenger: messenger
        )
        eventChannel.setStreamHandler(self)

        let methodChannel = FlutterMethodChannel.init(
            name: "uk.co.wanyoo.wy.method",
            binaryMessenger: messenger
        )

        methodChannel.setMethodCallHandler {[weak self](flutterMethodCall, flutterResult) in
            #if SQ_DUO_PREVIEW && targetEnvironment(simulator)
            if flutterMethodCall.method == "duoDisplayRegions" {
                flutterResult(self?.displayRegions())
                return
            }
            #endif
            if flutterMethodCall.method == "verifyCard" {
//                let cardNumber = param["cardNumber"]!
//                print("cardNumber::::"+cardNumber)
//                let cardFine = PPOLuhn.validate(cardNumber)
//                print(cardFine)
                flutterResult("")
            } else if flutterMethodCall.method == "getCardPay" {
//                let token = param["token"]!
//                let cardNumber = param["cardNumber"]!
//                let cardHolder = param["cardHolder"]!
//                let exDate = param["exDate"]!
//                let cvCode = param["cvCode"]!
//                let orderId = param["orderId"]!
//                let amount = param["amount"]!
//                let recurring = param["recurring"]!
//
//                print(token)
//
//                let transaction = PPOTransaction()
//                transaction.currency = "GBP"
//                transaction.amount = NSDecimalNumber(string: amount)
//                transaction.transactionDescription = "SideQuest Transaction"
//                transaction.merchantRef = orderId
//                transaction.isRecurring = recurring
//                transaction.isDeferred = "false"
//
//                let card = PPOCard()
//                card.pan = cardNumber
//                card.cvv = cvCode
//                card.expiry = exDate
//                card.cardHolderName = cardHolder
//
//                let billingAddress = PPOBillingAddress()
//                billingAddress.line1 = ""
//                billingAddress.line2 = ""
//                billingAddress.line3 = ""
//                billingAddress.line4 = ""
//                billingAddress.city = ""
//                billingAddress.region = ""
//                billingAddress.postcode = ""
//                billingAddress.countryCode = "GBR"
//
//                let customer = PPOCustomer()
//                customer.email = ""
//                customer.dateOfBirth = ""
//                customer.telephone = ""
//
//                let credentials = PPOCredentials()
//                credentials.clientToken = token
//                credentials.installationId = "8001699"
//                credentials.environment = PPOEnvironmentProduction
//
//                let customFieldSDKVersion = PPOCustomField()
//                customFieldSDKVersion.name = "sdkVersion"
//                customFieldSDKVersion.value = "1.0.2"
//
//                let customFieldMerchantAppName = PPOCustomField()
//                customFieldMerchantAppName.name = "merchantAppName"
//                customFieldMerchantAppName.value = "SideQuest"
//
//                let customFieldMerchantAppVersion = PPOCustomField()
//                customFieldMerchantAppVersion.name = "merchantAppVersion"
//                customFieldMerchantAppVersion.value = "1.0.0"
//
//                let customFieldsSet = NSMutableSet()
//                customFieldsSet.addObjects(from: [customFieldSDKVersion, customFieldMerchantAppName, customFieldMerchantAppVersion])
//
//                let payment = PPOPayment.init(self!)
//                payment.credentials = credentials
//                payment.transaction = transaction
//                payment.card = card
//                payment.address = billingAddress
//                payment.customer = customer
//                payment.customFields = customFieldsSet as! Set<PPOCustomField>
//
//                var result = [String: String]()
//
//                payment.processGuestPayment { (data:PPOPaymentResponse) in
//                    print("\(data.processing.status) \(data.transaction.transactionId)")
//                    if("SUCCESS" == data.processing.status) {
//                        result["code"] = "1"
//                        result["data"] = data.transaction.transactionId
//                    }else{
//                        result["code"] = "0"
//                        result["data"] = data.processing.result
//                    }
//                    self?.eventSink?(result)
//                } failure: { (error) in
//                    print(error.localizedDescription)
//                    result["code"] = "0"
//                    result["data"] = error.localizedDescription
//                    self?.eventSink?(result)
//                }


            } else {
                flutterResult(FlutterMethodNotImplemented)
            }
        }
  }

  #if SQ_DUO_PREVIEW && targetEnvironment(simulator)
  private func displayRegions() -> [String: Any]? {
      guard let scene = UIApplication.shared.connectedScenes
          .compactMap({ $0 as? UIWindowScene })
          .first(where: { $0.activationState == .foregroundActive }),
          let view = scene.keyWindow?.rootViewController?.view else { return nil }
      var result: [String: Any] = [
          "size": [view.bounds.width, view.bounds.height],
          "delegateHasWindow": window != nil
      ]
      if #available(iOS 27.1, *) {
          func frames(_ kind: UIView.ReservedRegion.Kind) -> [[CGFloat]] {
              view.reservedRegions(kind: kind).map {
                  [$0.frame.minX, $0.frame.minY, $0.frame.width, $0.frame.height]
              }
          }
          result["divisions"] = frames(.division)
          result["occlusions"] = frames(.occlusion)
      }
      return result
  }
  #endif
    
    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
            self.eventSink = events
            return nil
    }
        
    func onCancel(withArguments arguments: Any?) -> FlutterError? {
            self.eventSink = nil
            return nil
    }
}
