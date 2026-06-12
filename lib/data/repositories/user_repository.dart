import '../../models/app_user_profile.dart';
import '../firebase/firebase_user_service.dart';

class UserRepository {
  final FirebaseUserService _userService;

  UserRepository({FirebaseUserService? userService})
      : _userService = userService ?? FirebaseUserService();

  Future<AppUserProfile?> getUserProfile(String uid) {
    return _userService.getUserProfile(uid);
  }
}
