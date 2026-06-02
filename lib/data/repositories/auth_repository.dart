import 'package:firebase_auth/firebase_auth.dart';

import '../firebase/firebase_auth_service.dart';

class AuthRepository {
  final FirebaseAuthService _authService;

  AuthRepository({
    FirebaseAuthService? authService,
  }) : _authService = authService ?? FirebaseAuthService();

  User? get currentUser => _authService.currentUser;

  Future<User> login({
    required String email,
    required String password,
  }) async {
    final credential = await _authService.signIn(
      email: email,
      password: password,
    );

    final user = credential.user;

    if (user == null) {
      throw Exception('Не удалось выполнить вход');
    }

    return user;
  }

  Future<void> logout() {
    return _authService.signOut();
  }
}