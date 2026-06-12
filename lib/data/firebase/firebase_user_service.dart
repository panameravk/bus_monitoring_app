import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/app_user_profile.dart';

class FirebaseUserService {
  final FirebaseFirestore _firestore;

  FirebaseUserService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  Future<AppUserProfile?> getUserProfile(String uid) async {
    final document = await _firestore.collection('users').doc(uid).get();
    final data = document.data();

    if (!document.exists || data == null) {
      return null;
    }

    return AppUserProfile.fromMap(document.id, data);
  }
}
