import 'package:cargolink_core/cargolink_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'upload_service.dart';
import 'user_repository.dart';

/// Login, sign-up and logout with Firebase Authentication.
class AuthRepository {
  AuthRepository._();
  static final instance = AuthRepository._();

  FirebaseAuth get _auth => FirebaseAuth.instance;

  User? get currentUser => _auth.currentUser;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  /// True while sign-up is still writing `users/{uid}`, so the app does not
  /// briefly show the "complete your profile" screen.
  final ValueNotifier<bool> creatingProfile = ValueNotifier(false);

  Future<void> signIn(String email, String password) =>
      _auth.signInWithEmailAndPassword(email: email.trim(), password: password);

  Future<void> signUp({
    required String email,
    required String password,
    required String name,
    required String phone,
    required UserRole role,
    VehicleType? vehicleType,
    String? vehiclePlate,
  }) async {
    creatingProfile.value = true;
    try {
      final cred = await _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
      final user = cred.user!;
      await user.updateDisplayName(name.trim());
      await UserRepository.instance.createProfile(AppUser(
        uid: user.uid,
        name: name.trim(),
        email: email.trim(),
        phone: phone.trim(),
        role: role,
        vehicleType: role == UserRole.driver ? vehicleType : null,
        vehiclePlate: role == UserRole.driver ? vehiclePlate?.trim().toUpperCase() : null,
      ));
    } finally {
      creatingProfile.value = false;
    }
  }

  /// Google sign-in: a browser tab on Android, a popup on the web.
  Future<void> signInWithGoogle() async {
    final provider = GoogleAuthProvider()..setCustomParameters({'prompt': 'select_account'});
    if (kIsWeb) {
      await _auth.signInWithPopup(provider);
    } else {
      await _auth.signInWithProvider(provider);
    }
  }

  Future<void> sendPasswordReset(String email) => _auth.sendPasswordResetEmail(email: email.trim());

  Future<void> signOut() => _auth.signOut();

  /// Turns Firebase errors into short messages for a SnackBar.
  static String friendlyError(Object e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'invalid-email':
          return 'That email address is not valid.';
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
        case 'INVALID_LOGIN_CREDENTIALS':
          return 'Wrong email or password.';
        case 'email-already-in-use':
          return 'An account with this email already exists. Please log in.';
        case 'weak-password':
          return 'Password is too weak. Use at least 6 characters.';
        case 'user-disabled':
          return 'This account has been disabled.';
        case 'too-many-requests':
          return 'Too many attempts. Please wait a minute and try again.';
        case 'network-request-failed':
          return 'No internet connection.';
        case 'web-context-canceled':
        case 'canceled':
        case 'popup-closed-by-user':
          return 'Sign-in was cancelled.';
      }
      return e.message ?? 'Sign-in failed (${e.code}).';
    }
    if (e is FirebaseException) {
      if (e.code == 'permission-denied') return 'You do not have permission to do that.';
      if (e.code == 'unavailable') return 'No internet connection.';
      return e.message ?? 'Something went wrong (${e.code}).';
    }
    if (e is UploadException) return e.message;
    return 'Something went wrong: $e';
  }
}
