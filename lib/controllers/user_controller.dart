import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/user.dart';

class UserController extends GetxController {
  final Rx<UserModel> _user = UserModel.empty.obs;

  UserModel get user      => _user.value;
  bool      get hasProfile => _user.value.isNotEmpty && (_user.value.name?.isNotEmpty ?? false);

  Future<void> loadProfile() async {
    final supabase = Supabase.instance.client;
    final authUser = supabase.auth.currentUser;

    if (authUser == null) {
      clear();
      return;
    }

    Map<String, dynamic>? row;
    try {
      row = await supabase
          .from('profiles')
          .select()
          .eq('id', authUser.id)
          .maybeSingle();
    } on PostgrestException {
      row = null;
    }

    _user.value = UserModel.fromProfile(
      id:      authUser.id,
      email:   authUser.email,
      profile: row,
    );
  }

  Future<void> updateProfile({
    String? name,
    String? phone,
    String? avatarUrl,
  }) async {
    final supabase = Supabase.instance.client;
    final authUser = supabase.auth.currentUser;
    if (authUser == null) return;

    final payload = <String, dynamic>{
      'id': authUser.id,
      if (name      != null) 'name':       name,
      if (phone     != null) 'phone':      phone,
      if (avatarUrl != null) 'avatar_url': avatarUrl,
      'updated_at': DateTime.now().toIso8601String(),
    };

    await supabase.from('profiles').upsert(payload);
    _user.value = _user.value.copyWith(
      name:      name,
      phone:     phone,
      avatarUrl: avatarUrl,
    );
  }

  void clear() {
    _user.value = UserModel.empty;
  }
}
