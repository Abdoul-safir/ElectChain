import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'blocs/auth/auth_bloc.dart';
import 'blocs/auth/auth_event.dart';
import 'blocs/auth/auth_state.dart';
import 'cubits/election/election_cubit.dart';
import 'cubits/organization/organization_cubit.dart';
import 'repositories/repositories.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';
import 'utils/messenger.dart';

class VotingApp extends StatefulWidget {
  const VotingApp({super.key});

  @override
  State<VotingApp> createState() => _VotingAppState();
}

class _VotingAppState extends State<VotingApp> {
  late final AuthRepository _authRepo;
  late final ElectionsRepository _electionsRepo;
  late final OrganizationRepository _orgRepo;
  late final StorageRepository _storageRepo;
  late final AuthBloc _authBloc;
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _authRepo       = AuthRepository();
    _electionsRepo  = ElectionsRepository();
    _orgRepo        = OrganizationRepository();
    _storageRepo    = StorageRepository();
    _authBloc       = AuthBloc(repository: _authRepo)..add(const AuthSubscribed());
    _router         = createAppRouter(_authBloc);
  }

  @override
  void dispose() {
    _authBloc.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: _authRepo),
        RepositoryProvider.value(value: _electionsRepo),
        RepositoryProvider.value(value: _orgRepo),
        RepositoryProvider.value(value: _storageRepo),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider.value(value: _authBloc),
          BlocProvider(
            create: (ctx) => ElectionCubit(
              elections: ctx.read<ElectionsRepository>(),
              auth:      ctx.read<AuthRepository>(),
            ),
          ),
          BlocProvider(
            create: (ctx) => OrganizationCubit(ctx.read<OrganizationRepository>()),
          ),
        ],
        child: MultiBlocListener(
          listeners: [
            BlocListener<AuthBloc, AuthState>(
              listenWhen: (_, s) => s is AuthFailure,
              listener: (_, state) {
                if (state is AuthFailure) {
                  showAppSnackBar(state.message);
                }
              },
            ),
            BlocListener<AuthBloc, AuthState>(
              listener: (context, state) {
                final elections = context.read<ElectionCubit>();
                final orgs      = context.read<OrganizationCubit>();
                if (state is AuthAuthenticated) {
                  elections.refreshAll();
                  orgs.loadAll();
                } else if (state is AuthUnauthenticated) {
                  elections.reset();
                  orgs.reset();
                }
              },
            ),
          ],
          child: MaterialApp.router(
            debugShowCheckedModeBanner: false,
            title: 'VotingSystem',
            theme: buildAppTheme(),
            scaffoldMessengerKey: rootScaffoldMessengerKey,
            routerConfig: _router,
          ),
        ),
      ),
    );
  }
}
