import 'dart:async';

import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/router/app_router.dart';
import 'core/config/supabase/setup.dart';
import 'core/config/themes/app_theme.dart';
import 'core/utils/resources/supabase.dart';
import 'features/about/data/app_package_info.dart';
import 'features/leaderboard/presentation/provider/user_provider.dart';
import 'features/quiz/presentation/provider/quiz_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  usePathUrlStrategy();

  await setupSupabase();
  await AppPackageInfo().init();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (context) => QuizProvider(),
        ),
        ChangeNotifierProvider(
          create: (context) => UserProvider(),
        ),
      ],
      child: MaterialApp.router(
        title: 'SupaQuiz',
        theme: AppTheme.lightTheme,
        routerConfig: appRouter.config(),
      ),
    );
  }
}

@RoutePage(name: 'HomeRoute')
class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  late final StreamSubscription<AuthState> _authSubscription;

  @override
  void initState() {
    super.initState();

    _routeForCurrentSession();

    _authSubscription = supabase.auth.onAuthStateChange.listen((state) {
      switch (state.event) {
        case AuthChangeEvent.signedIn:
          appRouter.replaceAll([const SkeletonRoute()]);
          break;
        case AuthChangeEvent.signedOut:
        case AuthChangeEvent.userDeleted:
          appRouter.replaceAll([const AuthRoute()]);
          break;
        case AuthChangeEvent.initialSession:
        case AuthChangeEvent.passwordRecovery:
        case AuthChangeEvent.tokenRefreshed:
        case AuthChangeEvent.userUpdated:
        case AuthChangeEvent.mfaChallengeVerified:
          break;
      }
    });
  }

  void _routeForCurrentSession() {
    if (supabase.auth.currentSession == null) {
      appRouter.replaceAll([const AuthRoute()]);
    } else {
      appRouter.replaceAll([const SkeletonRoute()]);
    }
  }

  @override
  void dispose() {
    _authSubscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return const AutoRouter();
  }
}
