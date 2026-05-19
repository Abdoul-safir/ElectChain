import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/user.dart';

/// Thin wrapper around supabase_flutter auth + profiles table.
/// No UI dependencies, no GetX. Consumed by AuthBloc + ProfileCubit.
class AuthRepository {
  AuthRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  // ---------------- Auth state ----------------

  User? get currentUser => _client.auth.currentUser;
  bool  get isSignedIn  => currentUser != null;
  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  // ---------------- Sign-in / sign-up / sign-out ----------------

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) =>
      _client.auth.signInWithPassword(email: email, password: password);

  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String name,
    String?         phone,
  }) =>
      _client.auth.signUp(
        email: email,
        password: password,
        data: {
          'name':              name,
          if (phone != null) 'phone': phone,
        },
      );

  Future<void> signOut() => _client.auth.signOut();

  // ---------------- Profile ----------------

  Future<UserModel> loadProfile() async {
    final authUser = currentUser;
    if (authUser == null) return UserModel.empty;

    Map<String, dynamic>? row;
    try {
      row = await _client
          .from('profiles')
          .select()
          .eq('id', authUser.id)
          .maybeSingle();
    } on PostgrestException {
      row = null;
    }

    return UserModel.fromProfile(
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
    final authUser = currentUser;
    if (authUser == null) return;

    final payload = <String, dynamic>{
      'id': authUser.id,
      if (name      != null) 'name':       name,
      if (phone     != null) 'phone':      phone,
      if (avatarUrl != null) 'avatar_url': avatarUrl,
      'updated_at': DateTime.now().toIso8601String(),
    };

    await _client.from('profiles').upsert(payload);
  }
}
