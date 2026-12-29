import 'dart:math' as math;

import 'package:ai_barcode/ai_barcode.dart';
import 'package:extended_image/extended_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../config/icon_font.dart';
import '../../../../controller/user_controller.dart';
import '../../../../image_utils.dart';
import '../../../../utils/storage_manager.dart';

class MyQrCodePage extends StatelessWidget {
  final controller = CreatorController();

  @override
  Widget build(BuildContext context) => MemberCodeView(
    name: UserController.find.userProfile.nickName,
    avatar: ExtendedImage.network(UserController.find.userProfile.avatar, fit: BoxFit.cover),
    code: PlatformAiBarcodeCreatorWidget(
      creatorController: controller,
      initialValue: StorageManager.getToken(),
    ),
    onScan: () => UserController.find.scan(),
  );
}

class MemberCodeView extends StatelessWidget {
  const MemberCodeView({
    super.key,
    required this.name,
    required this.avatar,
    required this.code,
    required this.onScan,
  });

  final String name;
  final Widget avatar;
  final Widget code;
  final VoidCallback onScan;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Container(
            height: 300.h,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF3A3859), Color(0xFF4B385A), Color(0xFF1B1A1E)],
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                SizedBox(
                  height: 52,
                  child: NavigationToolbar(
                    leading: IconButton(
                      tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                      onPressed: () => Navigator.maybePop(context),
                      icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 18),
                    ),
                    middle: Text(
                      'Scan QR code'.tr,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontFamily: FONT_LIGHT,
                      ),
                    ),
                    trailing: const SizedBox(width: 48),
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, bounds) {
                      final compact = bounds.maxHeight < 500;
                      final short = bounds.maxHeight < 380;
                      final side = math.min(
                        math.max(0.0, bounds.maxWidth - 64),
                        (bounds.maxHeight * .4).clamp(170.0, 240.0),
                      );
                      return SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(horizontal: 15),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: bounds.maxHeight),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 400),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(height: compact ? 4 : 12),
                                  _card(side, compact, short),
                                  SizedBox(height: compact ? 8 : 20),
                                  _scanButton(),
                                  SizedBox(height: compact ? 6 : 24),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(double side, bool compact, bool short) => Stack(
    alignment: Alignment.topCenter,
    children: [
      Container(
        width: double.infinity,
        margin: EdgeInsets.only(top: compact ? 21 : 33),
        padding: compact
            ? const EdgeInsets.fromLTRB(12, 28, 12, 10)
            : const EdgeInsets.fromLTRB(12, 52, 12, 24),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFEECAFF), Color(0xFFFFDD97)],
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          children: [
            Text(
              name,
              maxLines: compact ? 1 : 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFF1B1A1E),
                fontSize: 20,
                fontWeight: FontWeight.w700,
                fontFamily: FONT_MEDIUM,
              ),
            ),
            SizedBox(height: compact ? 8 : 20),
            SizedBox.square(
              dimension: side,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  image: const DecorationImage(image: AssetImage(ImageUtils.qr_code_border)),
                  color: Colors.white.withAlpha(76),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Padding(padding: EdgeInsets.all(side / 11), child: code),
              ),
            ),
            if (!short) SizedBox(height: compact ? 6 : 18),
            if (!short)
              const Text(
                'Scan to link account',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFF262731),
                  fontSize: 14,
                  fontFamily: FONT_MEDIUM,
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
      ),
      ClipOval(
        child: SizedBox.square(dimension: compact ? 42 : 66, child: avatar),
      ),
    ],
  );

  Widget _scanButton() => DecoratedBox(
    decoration: BoxDecoration(
      gradient: const LinearGradient(colors: [Color(0xFFFF760E), Color(0xFFFFB20E)]),
      borderRadius: BorderRadius.circular(30),
    ),
    child: TextButton.icon(
      onPressed: onScan,
      style: TextButton.styleFrom(
        minimumSize: const Size(double.infinity, 48),
        foregroundColor: Colors.white,
      ),
      icon: Image.asset(ImageUtils.qr_code_icon, scale: 2),
      label: Text('Scan QR code'.tr, style: const TextStyle(fontFamily: FONT_MEDIUM, fontSize: 16)),
    ),
  );
}
