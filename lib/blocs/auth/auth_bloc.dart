import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../../models/user.dart';
import '../../repositories/auth_repository.dart';
import 'auth_event.dart';
import 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthRepository _repo;
  StreamSubscription<supabase.AuthState>? _sub;

  AuthBloc({required AuthRepository repository})
      : _repo = repository,
        super(const AuthInitial()) {
    on<AuthSubscribed>(_onSubscribed);
    on<AuthSessionChanged>(_onSessionChanged);
    on<AuthSignInRequested>(_onSignIn);
    on<AuthSignUpRequested>(_onSignUp);
    on<AuthSignOutRequested>(_onSignOut);
    on<AuthProfileUpdateRequested>(_onProfileUpdate);
  }

  Future<void> _onSubscribed(AuthSubscribed event, Emitter<AuthState> emit) async {
    // Seed with current session synchronously.
    if (_repo.isSignedIn) {
      final profile = await _repo.loadProfile();
      emit(AuthAuthenticated(profile));
    } else {
      emit(const AuthUnauthenticated());
    }

    // Listen to subsequent auth state changes from supabase.
    _sub?.cancel();
    _sub = _repo.authStateChanges.listen(
      (state) => add(AuthSessionChanged(state.event, state.session)),
    );
  }

  Future<void> _onSessionChanged(
    AuthSessionChanged event,
    Emitter<AuthState> emit,
  ) async {
    switch (event.event) {
      case supabase.AuthChangeEvent.signedIn:
      case supabase.AuthChangeEvent.tokenRefreshed:
      case supabase.AuthChangeEvent.userUpdated:
        final profile = await _repo.loadProfile();
        emit(AuthAuthenticated(profile));
      case supabase.AuthChangeEvent.signedOut:
        emit(const AuthUnauthenticated());
      default:
        break;
    }
  }

  Future<void> _onSignIn(
    AuthSignInRequested event,
    Emitter<AuthState> emit,
  ) async {
    final prior = state;
    emit(const AuthInProgress());
    try {
      await _repo.signIn(email: event.email, password: event.password);
      // AuthSessionChanged will follow via the stream and emit Authenticated.
    } on supabase.AuthException catch (e) {
      emit(AuthFailure(e.message));
      emit(prior is AuthAuthenticated ? prior : const AuthUnauthenticated());
    } catch (e) {
      emit(AuthFailure('Unexpected error: $e'));
      emit(prior is AuthAuthenticated ? prior : const AuthUnauthenticated());
    }
  }

  Future<void> _onSignUp(
    AuthSignUpRequested event,
    Emitter<AuthState> emit,
  ) async {
    final prior = state;
    emit(const AuthInProgress());
    try {
      final res = await _repo.signUp(
        email:    event.email,
        password: event.password,
        name:     event.name,
        phone:    event.phone,
      );
      if (res.user == null) {
        emit(const AuthFailure('Account could not be created.'));
        emit(prior is AuthAuthenticated ? prior : const AuthUnauthenticated());
        return;
      }
      // Fill profile in case the trigger didn't pick up metadata.
      await _repo.updateProfile(name: event.name, phone: event.phone);

      if (res.session != null) {
        // Email confirmation disabled — session already established.
        final profile = await _repo.loadProfile();
        emit(AuthAuthenticated(profile));
      } else {
        // Confirmation required.
        emit(const AuthUnauthenticated());
      }
    } on supabase.AuthException catch (e) {
      emit(AuthFailure(e.message));
      emit(prior is AuthAuthenticated ? prior : const AuthUnauthenticated());
    } catch (e) {
      emit(AuthFailure('Unexpected error: $e'));
      emit(prior is AuthAuthenticated ? prior : const AuthUnauthenticated());
    }
  }

  Future<void> _onSignOut(
    AuthSignOutRequested event,
    Emitter<AuthState> emit,
  ) async {
    try {
      await _repo.signOut();
      // AuthSessionChanged(signedOut) will emit Unauthenticated.
    } catch (e) {
      emit(AuthFailure('Sign-out failed: $e'));
    }
  }

  Future<void> _onProfileUpdate(
    AuthProfileUpdateRequested event,
    Emitter<AuthState> emit,
  ) async {
    if (state is! AuthAuthenticated) return;
    final current = (state as AuthAuthenticated).user;
    try {
      await _repo.updateProfile(
        name:      event.name,
        phone:     event.phone,
        avatarUrl: event.avatarUrl,
      );
      final updated = UserModel(
        id:        current.id,
        email:     current.email,
        name:      event.name      ?? current.name,
        phone:     event.phone     ?? current.phone,
        avatarUrl: event.avatarUrl ?? current.avatarUrl,
      );
      emit(AuthAuthenticated(updated));
    } catch (e) {
      emit(AuthFailure('Could not update profile: $e'));
      emit(AuthAuthenticated(current));
    }
  }

  @override
  Future<void> close() {
    _sub?.cancel();
    return super.close();
  }
}
