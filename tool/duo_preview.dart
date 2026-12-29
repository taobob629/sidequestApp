// Offline-only simulator entry point. Never initialize production services here.
import 'dart:async';
import 'dart:io';
import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:ai_barcode/ai_barcode.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:sq_hub_app/config/app_color.dart';
import 'package:sq_hub_app/config/icon_font.dart';
import 'package:sq_hub_app/image_utils.dart';
import 'package:sq_hub_app/model/booking_model.dart';
import 'package:sq_hub_app/model/tab_news_model.dart';
import 'package:sq_hub_app/ui/pages/booking/booking_dialog.dart';
import 'package:sq_hub_app/ui/pages/home/tab_news_page.dart';
import 'package:sq_hub_app/ui/pages/profile/qrcode/my_qr_code_page.dart';
import 'package:sq_hub_app/widget/app_viewport.dart';
import 'package:sq_hub_app/widget/tab_button.dart';

class _Offline extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      throw StateError('The Duo preview cannot access the network.');
}

void main() {
  if (!kDebugMode) throw UnsupportedError('Debug simulator builds only');
  WidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = _Offline();
  Get.put<TabNewsPageController>(SampleNewsController());
  runApp(const _Measurements(child: DuoPreview()));
}

// UIKit reports logical points. Never reuse a previous window's divisions after a resize.
MediaQueryData withDuoRegions(MediaQueryData media, Map<String, dynamic>? native) {
  if (native?['size'] case [num width, num height]) {
    final divisions = native?['divisions'];
    if (divisions is List &&
        (width - media.size.width).abs() < 1 &&
        (height - media.size.height).abs() < 1 &&
        AppViewport.contentBounds(media).size == media.size) {
      for (final frame in divisions) {
        if (frame case [num x, num y, num w, num h]) {
          final candidate = media.copyWith(
            displayFeatures: [
              ...media.displayFeatures,
              DisplayFeature(
                bounds: Rect.fromLTWH(x.toDouble(), y.toDouble(), w.toDouble(), h.toDouble()),
                type: DisplayFeatureType.fold,
                state: DisplayFeatureState.postureHalfOpened,
              ),
            ],
          );
          if (AppViewport.contentBounds(candidate).size != media.size) return candidate;
        }
      }
    }
  }
  return media;
}

class _Measurements extends StatefulWidget {
  const _Measurements({required this.child});
  final Widget child;
  @override
  State<_Measurements> createState() => _MeasurementsState();
}

class _MeasurementsState extends State<_Measurements> with WidgetsBindingObserver {
  static const _channel = MethodChannel('uk.co.wanyoo.wy.method');
  Timer? _timer;
  Map<String, dynamic>? _regions;
  String? _last;
  int _resumes = 0;

  @override
  void initState() {
    super.initState();
    // A partial fold may change the reserved region without resizing the window.
    if (Platform.isIOS) {
      WidgetsBinding.instance.addObserver(this);
      _timer = Timer.periodic(const Duration(milliseconds: 500), (_) => _measure());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _resumes++;
  }

  Future<void> _measure() async {
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return;
    final native = await _channel.invokeMapMethod<String, dynamic>('duoDisplayRegions');
    if (!mounted || native == null) return;
    final media = MediaQuery.of(context);
    final line =
        'DUO pid=$pid resume=$_resumes window=${media.size} safe=${media.padding} keyboard=${media.viewInsets} '
        'flutter=${media.displayFeatures} native=$native';
    final request = File('${Directory.systemTemp.path}/duo-capture');
    final capturing = request.existsSync();
    if (_last == line && !capturing) return;
    _last = line;
    debugPrint(line);
    File(
      '${Directory.systemTemp.path}/duo-metrics.txt',
    ).writeAsStringSync('${DateTime.now().toIso8601String()} $line\n', mode: FileMode.append);
    if (capturing) request.deleteSync();
    setState(() => _regions = native);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MediaQuery(data: withDuoRegions(MediaQuery.of(context), _regions), child: widget.child);
  }
}

class DuoPreview extends StatelessWidget {
  const DuoPreview({super.key});

  @override
  Widget build(BuildContext context) => AppViewport(
    builder: (context) => GetMaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: FONT_LIGHT,
        scaffoldBackgroundColor: AppColor.background,
        colorScheme: const ColorScheme.dark(primary: AppColor.yellow),
      ),
      home: const _SampleHome(),
    ),
  );
}

const _fixtures = [
  ('Friday night at SideQuest', 'night-owl', Color(0xff543060)),
  ('The weekend challenge', 'weekend-player', Color(0xff954326)),
  ('Discover the new season', 'legend', Color(0xff273f66)),
  ('Play together, earn badges', 'gear-up', Color(0xff175650)),
];

class SampleNewsController extends TabNewsPageController {
  @override
  Future<List<TabNewsListElement>> loadData({int pageNum = 1}) async {
    headLineList.assignAll([
      for (int i = 0; i < _fixtures.length; i++)
        Headline(id: i, title: _fixtures[i].$1, image: '$i', createTime: 'SideQuest • Preview'),
    ]);
    return [
      for (int i = 0; i < _fixtures.length; i++)
        TabNewsListElement(id: i, title: _fixtures[i].$1, imageList: ['$i'], time: 'Sample news'),
    ];
  }
}

class _SampleNews extends TabNewsPage {
  @override
  void openNews(int id) => _notice('Offline news preview');

  @override
  Widget cover(String url, double width, double height) {
    final fixture = _fixtures[int.parse(url)];
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(color: fixture.$3, borderRadius: BorderRadius.circular(16)),
      child: Image.asset('assets/images/honours/${fixture.$2}.png', fit: BoxFit.contain),
    );
  }
}

void _notice(String text) {
  ScaffoldMessenger.of(Get.context!).showSnackBar(SnackBar(content: Text(text)));
}

class _SampleHome extends StatelessWidget {
  const _SampleHome();

  @override
  Widget build(BuildContext context) {
    const tabs = [
      (ImageUtils.tab_home, ImageUtils.tab_home_normal),
      (ImageUtils.tab_stores, ImageUtils.tab_stores_normal),
      (ImageUtils.tab_tea, ImageUtils.tab_tea_normal),
      (ImageUtils.tab_profile, ImageUtils.tab_profile_normal),
    ];
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(child: _SampleNews()),
            ColoredBox(
              color: const Color(0xff141517),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (var i = 0; i < tabs.length; i++)
                    TabButton(
                      index: i,
                      currentIndex: 0,
                      selectIconName: tabs[i].$1,
                      normalIconName: tabs[i].$2,
                      onTap: () {
                        if (i == 1) {
                          Get.bottomSheet(const SampleBooking(), isScrollControlled: true);
                        } else if (i == 3) {
                          Get.to(() => sampleMemberCode());
                        } else {
                          _notice('Offline preview • Stores → Booking • Profile → QR');
                        }
                      },
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget sampleMemberCode() {
  const demo = 'SIDEQUEST-OFFLINE-DEMO';
  return MemberCodeView(
    name: 'Alex • Demo',
    avatar: Image.asset(ImageUtils.default_logo, fit: BoxFit.cover),
    code: Platform.isIOS
        ? PlatformAiBarcodeCreatorWidget(creatorController: CreatorController(), initialValue: demo)
        : QrImageView(data: demo, backgroundColor: Colors.white),
    onScan: () => _notice('Offline preview • Camera disabled'),
  );
}

class SampleBooking extends BookingDialog {
  const SampleBooking({bool chooseStore = true}) : super(chooseStore, 1, '07700 900123');

  @override
  BookingDialogState createState() => SampleBookingState();
}

class SampleBookingState extends BookingDialogState {
  int contactLoads = 0;
  int storeLoads = 0;

  @override
  void requestData() {
    contactLoads++;
    storeContact.value = 'Offline preview • No booking will be sent.';
    time.value = DateTime(2027, 2, 10, 18);
    ifSelectDuration.value = ifSelectHowLong.value = ifSelectRoom.value = true;
    duration.value = BookingSelectModel()..name = '2 hours';
    area.value = BookingSelectModel()..name = 'Duo Room';
    players.value = 2;
  }

  @override
  void requestStoresData() {
    storeLoads++;
    selectStore.value = BookingSelectModel()..name = 'SideQuest • Demo';
  }

  @override
  void storeSelect() => _notice('Demo store');
  @override
  void showSelectTime() => _notice('Demo time');
  @override
  void showSelectRoom() => _notice('Demo room');
  @override
  void showSelectPlayers() => players.value = players.value == 2 ? 1 : 2;
  @override
  void booking() => _notice('Offline • No order submitted');
}
