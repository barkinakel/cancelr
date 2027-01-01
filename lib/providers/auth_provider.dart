import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../services/auth_service.dart';

// Holds the signed-in user and tells the screens when it changes.
class AuthProvider extends ChangeNotifier {
  AuthProvider() {
    _user = _service.currentUser;
    _authSub = _service.authStateChanges().listen((user) {
      _user = user;
      notifyListeners();
    });
  }

  final AuthService _service = AuthService();
  StreamSubscription<User?>? _authSub;
  User? _user;

  // Anonymous users from early Step 3 testing do not count as logged in.
  bool get isLoggedIn => _user != null && !_user!.isAnonymous;

  // The signed-in user's id, used to keep each user's local data separate.
  String? get uid => _user?.uid;

  String get displayName => _user?.displayName ?? '';
  String get email => _user?.email ?? '';

  // Each method returns null on success, or a message to show the user.
  Future<String?> signIn(String email, String password) async {
    try {
      await _service.signIn(email, password);
      return null;
    } on FirebaseAuthException catch (e) {
      return AuthService.messageFor(e.code);
    }
  }

  Future<String?> signUp(String name, String email, String password) async {
    try {
      await _service.signUp(name, email, password);
      // Read the user again so the new display name is shown.
      _user = _service.currentUser;
      notifyListeners();
      return null;
    } on FirebaseAuthException catch (e) {
      return AuthService.messageFor(e.code);
    }
  }

  Future<String?> sendPasswordReset(String email) async {
    try {
      await _service.sendPasswordReset(email);
      return null;
    } on FirebaseAuthException catch (e) {
      return AuthService.messageFor(e.code);
    }
  }

  Future<void> signOut() => _service.signOut();

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}