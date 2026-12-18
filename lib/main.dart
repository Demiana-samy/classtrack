import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:classtrack/core/config/firebase_setup.dart';
import 'package:classtrack/core/config/server_address.dart';
import 'package:classtrack/core/di/injection.dart';
import 'package:classtrack/core/error/error_messages.dart';
import 'package:classtrack/core/router/app_router.dart';
import 'package:classtrack/core/theme/app_theme.dart';
import 'package:classtrack/core/widgets/app_logo.dart';
import 'package:classtrack/core/widgets/error_view.dart';
import 'package:classtrack/core/widgets/server_address_app.dart';
import 'package:classtrack/features/auth/presentation/viewmodels/auth_view_model.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (needsServerAddress) {
    final host = await ServerAddress.findWorking();
    if (host == null) {
      runApp(ServerAddressApp(
        initialHost: await ServerAddress.load() ?? '',
        onConnected: (host) async {
          await ServerAddress.save(host);
          await _start(emulatorHost: host);
        },
      ));
      return;
    }
    return _start(emulatorHost: host);
  }
  await _start();
}

Future<void> _start({String emulatorHost = 'localhost'}) async {
  try {
    await initFirebase(emulatorHost: emulatorHost);
    setupDi();
    final auth = sl<AuthViewModel>()..start();
    runApp(ClassTrackApp(auth: auth));
  } catch (e) {
    runApp(BootstrapErrorApp(message: ErrorMessages.bootstrap(e)));
  }
}

class ClassTrackApp extends StatefulWidget {
  const ClassTrackApp({super.key, required this.auth});

  final AuthViewModel auth;

  @override
  State<ClassTrackApp> createState() => _ClassTrackAppState();
}

class _ClassTrackAppState extends State<ClassTrackApp> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) syncAuthRoute(widget.auth.state);
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: widget.auth,
      child: BlocListener<AuthViewModel, AuthState>(
        listenWhen: (previous, current) =>
            previous.status != current.status || previous.user != current.user,
        listener: (context, state) => syncAuthRoute(state),
        child: MaterialApp(
          navigatorKey: appNavigatorKey,
          title: 'ClassTrack',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.dark,
          initialRoute: AppRoutes.splash,
          routes: AppRoutes.routes,
          onGenerateRoute: AppRoutes.onGenerateRoute,
        ),
      ),
    );
  }
}

/// Shown when Firebase cannot start. Never leaves the user on a blank screen.
class BootstrapErrorApp extends StatelessWidget {
  const BootstrapErrorApp({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ClassTrack',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: Scaffold(
        body: Column(
          children: [
            const SizedBox(height: 48),
            const AppLogo(size: 72, hero: false),
            Expanded(
              child: ErrorView(
                title: 'Could not start ClassTrack',
                message: message,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
