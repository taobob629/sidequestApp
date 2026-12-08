package uk.co.sidequest.wy

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Bundle
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import androidx.annotation.NonNull
import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
import com.tencent.mm.opensdk.constants.ConstantsAPI
import com.tencent.mm.opensdk.modelpay.PayReq
import com.tencent.mm.opensdk.openapi.IWXAPI
import com.tencent.mm.opensdk.openapi.WXAPIFactory
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugins.GeneratedPluginRegistrant
import org.json.JSONObject
import java.util.Locale

class MainActivity : FlutterFragmentActivity() {
    private lateinit var eventChannel: EventChannel
    var eventSink: EventChannel.EventSink? = null
    var wxApi: IWXAPI? = null
    private val _wxAppId = "wx736c6b186e6f1da8"
    private var mMessageReceiver: BroadcastReceiver? = null

    private lateinit var methodChannel: MethodChannel


    override fun onCreate(savedInstanceState: Bundle?) {
        // flutter_stripe attaches transient fragments whose constructor state
        // cannot be recreated after Android kills the process. Restoring those
        // fragments causes Fragment$InstantiationException on the next launch,
        // so always create a fresh Flutter/Stripe fragment state instead.
        if (isHuaweiDevice()) {
            // Huawei/HarmonyOS devices skip the custom splash completely.
            // Restore the normal app theme immediately and do not keep a
            // branded starting window on screen.
            setTheme(R.style.NormalTheme)
            super.onCreate(null)
        } else {
            // Install before super so Android can draw the branded starting
            // window while Flutter initializes. The icon animation loops
            // independently; the system removes the splash when Flutter draws
            // its first frame.
            val splashStartedAt = SystemClock.uptimeMillis()
            val splashScreen = installSplashScreen()
            splashScreen.setKeepOnScreenCondition {
                SystemClock.uptimeMillis() - splashStartedAt < 520L
            }
            super.onCreate(null)
        }

        val notificationManager: NotificationManager =
            getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O) {
            val systemChannel = NotificationChannel(
                "system",
                "System Notification",
                NotificationManager.IMPORTANCE_HIGH
            )
            notificationManager.createNotificationChannel(systemChannel)

            val msgChannel =
                NotificationChannel("message", "Users Message", NotificationManager.IMPORTANCE_HIGH)
            notificationManager.createNotificationChannel(msgChannel)
        }

        wxApi = WXAPIFactory.createWXAPI(this, _wxAppId)
        wxApi?.registerApp(_wxAppId)

        mMessageReceiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                wxApi?.registerApp(_wxAppId) // 将该app注册到微信
            }
        }
        registerReceiver(
            mMessageReceiver,
            IntentFilter(ConstantsAPI.ACTION_REFRESH_WXAPP),
            Context.RECEIVER_NOT_EXPORTED
        )
    }

    override fun onDestroy() {
        unregisterReceiver(mMessageReceiver)
        super.onDestroy()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
    }

    override fun onStart() {
        super.onStart()
        val custom = this.intent.getStringExtra("custom")//远程推送启动app后跳转页面
        sendMsgEvent(custom)
    }

    private fun sendMsgEvent(custom: String?) {
        if (custom != null && custom.isNotEmpty()) {
            val mainThread = Handler(Looper.getMainLooper())
            mainThread.postDelayed({ eventSink?.success(custom) }, 200)
        }
    }

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        GeneratedPluginRegistrant.registerWith(flutterEngine)

        eventChannel =
            EventChannel(flutterEngine.dartExecutor.binaryMessenger, "uk.co.wanyoo.wy.event.msg")
        eventChannel.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                eventSink = events
                Log.d("Android", "EventChannel onListen called")
            }

            override fun onCancel(arguments: Any?) {
                Log.w("Android", "EventChannel onCancel called")
            }
        })

        methodChannel =
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "uk.co.wanyoo.wy.method")
        methodChannel.setMethodCallHandler { methodCall: MethodCall, result: MethodChannel.Result ->
            when (methodCall.method) {
                "test" -> {
                    val info = methodCall.argument<String>("info").toString()
                    Log.d("Android", "flutter call test info = $info")
                }

                "getWxpay" -> {
                    val info = methodCall.argument<String>("info").toString()
                    Log.d("Android", "wx pay info = $info")
                    val json = JSONObject(info)
                    val req = PayReq()
                    req.appId = json.getString("appid")
                    req.partnerId = json.getString("partnerid")
                    req.prepayId = json.getString("prepayid")
                    req.nonceStr = json.getString("noncestr")
                    req.timeStamp = json.getString("timestamp")
                    req.packageValue = json.getString("package")
                    req.sign = json.getString("sign")
                    wxApi?.sendReq(req)
                    result.success(info)
                }

                "isHuaweiDevice" -> {
                    result.success(isHuaweiDevice())
                }

                else -> {
                    result.notImplemented()
                }
            }
        }
    }

    private fun isHuaweiDevice(): Boolean {
        val manufacturer = Build.MANUFACTURER.orEmpty().lowercase(Locale.ROOT)
        val brand = Build.BRAND.orEmpty().lowercase(Locale.ROOT)
        return manufacturer.contains("huawei") || brand.contains("huawei")
    }
}
