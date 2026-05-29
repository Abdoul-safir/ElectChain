import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../blocs/auth/auth_bloc.dart';
import '../blocs/auth/auth_state.dart' show AuthAuthenticated, AuthInitial, AuthInProgress;
import '../models/candidate_model.dart';
import '../models/election_model.dart';
import '../screens/screens.dart';
import '../utils/go_router_refresh.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

GoRouter createAppRouter(AuthBloc authBloc) {
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/home',
    refreshListenable: GoRouterRefreshStream(authBloc.stream),
    redirect: (context, state) {
      final auth = authBloc.state;
      if (auth is AuthInitial || auth is AuthInProgress) return null;

      final loggedIn = auth is AuthAuthenticated;
      final loc = state.matchedLocation;
      final onAuth = loc == '/login' || loc == '/signup';

      if (!loggedIn && !onAuth) return '/login';
      if (loggedIn && onAuth) return '/home';
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (_, __) => const Login(),
      ),
      GoRoute(
        path: '/signup',
        builder: (_, __) => const AuthScreen(),
      ),
      GoRoute(
        path: '/home',
        builder: (_, __) => const ElectChain(),
      ),
      GoRoute(
        path: '/elections/new',
        builder: (_, __) => const NewVote(),
      ),
      GoRoute(
        path: '/elections/:id/setup',
        builder: (_, state) {
          final election = state.extra! as ElectionModel;
          return AddCandidate(election: election);
        },
      ),
      GoRoute(
        path: '/elections/:id/dashboard',
        builder: (_, state) {
          final election = state.extra! as ElectionModel;
          return VoteDashboard(election: election);
        },
      ),
      GoRoute(
        path: '/elections/:id/cast',
        builder: (_, state) {
          final election = state.extra! as ElectionModel;
          return CastVote(election: election);
        },
      ),
      GoRoute(
        path: '/elections/:id/results',
        builder: (_, state) {
          final election = state.extra! as ElectionModel;
          return VoterResults(election: election);
        },
      ),
      GoRoute(
        path: '/elections/:id/voters',
        builder: (_, state) {
          final election = state.extra! as ElectionModel;
          return VoterManagement(election: election);
        },
      ),
      GoRoute(
        path: '/elections/:id/candidates/add',
        builder: (_, state) {
          final election = state.extra! as ElectionModel;
          return AddVoteOptionScreen(election: election);
        },
      ),
      GoRoute(
        path: '/elections/:id/receipt',
        builder: (_, state) {
          final args = state.extra! as VoteReceiptArgs;
          return VoteReceiptScreen(
            election:     args.election,
            candidate:    args.candidate,
            receiptToken: args.receiptToken,
            castAt:       args.castAt,
          );
        },
      ),
      GoRoute(
        path: '/organizations/new',
        builder: (_, __) => const CreateOrganization(),
      ),
      GoRoute(
        path: '/organizations/:id',
        builder: (_, state) {
          final id = state.pathParameters['id']!;
          return OrganizationDetail(organizationId: id);
        },
      ),
    ],
  );
}

/// Arguments for the vote receipt route.
class VoteReceiptArgs {
  const VoteReceiptArgs({
    required this.election,
    required this.candidate,
    required this.receiptToken,
    required this.castAt,
  });

  final ElectionModel election;
  final CandidateModel candidate;
  final String receiptToken;
  final DateTime castAt;
}
