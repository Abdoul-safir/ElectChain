import 'dart:async';

import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'user_controller.dart';

class AuthController extends GetxController {
  final SupabaseClient _supabase = Supabase.instance.client;
  final Rxn<User> _authUser = Rxn<User>();
  StreamSubscription<AuthState>? _authSub;

  User?  get currentUser => _authUser.value;
  bool   get isSignedIn  => _authUser.value != null;
  String? get email      => _authUser.value?.email;

  @override
  void onInit() {
    super.onInit();
    _authUser.value = _supabase.auth.currentUser;
    if (_authUser.value != null) {
      Get.find<UserController>().loadProfile();
    }

    _authSub = _supabase.auth.onAuthStateChange.listen((state) {
      _authUser.value = state.session?.user;

      switch (state.event) {
        case AuthChangeEvent.signedIn:
        case AuthChangeEvent.tokenRefreshed:
        case AuthChangeEvent.userUpdated:
          Get.find<UserController>().loadProfile();
          break;
        case AuthChangeEvent.signedOut:
          Get.find<UserController>().clear();
          break;
        default:
          break;
      }
    });
  }

  @override
  void onClose() {
    _authSub?.cancel();
    super.onClose();
  }

  Future<bool> signUp({
    required String email,
    required String password,
    required String name,
    String? phone,
    String? avatarUrl,
  }) async {
    try {
      final res = await _supabase.auth.signUp(
        email: email,
        password: password,
        data: {
          'name':       name,
          if (phone     != null) 'phone':      phone,
          if (avatarUrl != null) 'avatar_url': avatarUrl,
        },
      );

      if (res.user == null) {
        Get.snackbar('Sign-up failed', 'Account could not be created.');
        return false;
      }

      // The on_auth_user_created trigger creates the profile row.
      // Fill in name/phone/avatar in case the trigger didn't pick them
      // up from raw_user_meta_data.
      await Get.find<UserController>().updateProfile(
        name:      name,
        phone:     phone,
        avatarUrl: avatarUrl,
      );

      return true;
    } on AuthException catch (e) {
      Get.snackbar('Sign-up failed', e.message);
      return false;
    } catch (_) {
      Get.snackbar('Sign-up failed', 'Unexpected error. Please try again.');
      return false;
    }
  }

  Future<bool> signIn({required String email, required String password}) async {
    try {
      await _supabase.auth.signInWithPassword(email: email, password: password);
      await Get.find<UserController>().loadProfile();
      return true;
    } on AuthException catch (e) {
      Get.snackbar('Sign-in failed', e.message);
      return false;
    }
  }

  Future<void> signOut() async {
    try {
      await _supabase.auth.signOut();
    } on AuthException catch (e) {
      Get.snackbar('Sign-out failed', e.message);
    }
  }
}
