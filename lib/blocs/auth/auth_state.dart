import 'package:equatable/equatable.dart';

import '../../models/user.dart';

/// Possible auth lifecycle states. AuthFailure is transient — the bloc emits
/// the prior state again immediately after so the failure surfaces once via
/// BlocListener and then state returns to its real value.
sealed class AuthState extends Equatable {
  const AuthState();
  @override
  List<Object?> get props => const [];
}

class AuthInitial extends AuthState {
  const AuthInitial();
}

/// In-flight sign-in / sign-up / sign-out.
class AuthInProgress extends AuthState {
  const AuthInProgress();
}

class AuthAuthenticated extends AuthState {
  final UserModel user;
  const AuthAuthenticated(this.user);
  @override
  List<Object?> get props => [user];
}

class AuthUnauthenticated extends AuthState {
  const AuthUnauthenticated();
}

class AuthFailure extends AuthState {
  final String message;
  const AuthFailure(this.message);
  @override
  List<Object?> get props => [message];
}
