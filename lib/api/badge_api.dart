import '../controller/user_controller.dart';
import '../model/achievement_badge.dart';
import '../utils/storage_manager.dart';
import 'wy_http.dart';

class BadgeApi {
  static Future<BadgeSnapshot> collection() async {
    final memberId = UserController.find.userProfile.memberId;
    final token = StorageManager.getToken();
    if (memberId <= 0 || token.isEmpty) {
      throw StateError('Sign in to view badges');
    }
    // Reuse the existing read-only honours snapshot; store scope is server-owned.
    final response = await http.post(
      '/web/client/honours',
      data: {'memberId': memberId},
    );
    if (UserController.find.userProfile.memberId != memberId ||
        StorageManager.getToken() != token) {
      throw StateError('Badge account changed');
    }
    return BadgeSnapshot.fromJson(response.data, baseUrl: http.options.baseUrl);
  }
}
