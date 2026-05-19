import 'package:equatable/equatable.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

sealed class AuthEvent extends Equatable {
  const AuthEvent();
  @override
  List<Object?> get props => const [];
}

/// Fired once at app start. Subscribes the bloc to Supabase auth state changes.
class AuthSubscribed extends AuthEvent {
  const AuthSubscribed();
}

class AuthSignInRequested extends AuthEvent {
  final String email;
  final String password;
  const AuthSignInRequested({required this.email, required this.password});
  @override
  List<Object?> get props => [email, password];
}

class AuthSignUpRequested extends AuthEvent {
  final String  email;
  final String  password;
  final String  name;
  final String? phone;
  const AuthSignUpRequested({
    required this.email,
    required this.password,
    required this.name,
    this.phone,
  });
  @override
  List<Object?> get props => [email, password, name, phone];
}

class AuthSignOutRequested extends AuthEvent {
  const AuthSignOutRequested();
}

/// Profile editing while signed in.
class AuthProfileUpdateRequested extends AuthEvent {
  final String? name;
  final String? phone;
  final String? avatarUrl;
  const AuthProfileUpdateRequested({this.name, this.phone, this.avatarUrl});
  @override
  List<Object?> get props => [name, phone, avatarUrl];
}

// ----- Internal (emitted by the auth state subscription) -----

class AuthSessionChanged extends AuthEvent {
  final supabase.AuthChangeEvent event;
  final supabase.Session?        session;
  const AuthSessionChanged(this.event, this.session);
  @override
  List<Object?> get props => [event, session];
}
