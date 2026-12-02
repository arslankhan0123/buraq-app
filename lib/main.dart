import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/api_client.dart';
import 'providers/auth_provider.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'services/location_tracker.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  final api = ApiClient();
  final auth = AuthProvider(api);
  final tracker = LocationTracker(api);
  auth.onSignedOut = tracker.stop;
  auth.init();

  runApp(MultiProvider(
    providers: [
      Provider<ApiClient>.value(value: api),
      ChangeNotifierProvider<AuthProvider>.value(value: auth),
      ChangeNotifierProvider<LocationTracker>.value(value: tracker),
    ],
    child: const BuraqApp(),
  ));
}

class BuraqApp extends StatelessWidget {
  const BuraqApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Buraq',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF0F766E),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorSchemeSeed: const Color(0xFF0F766E),
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      home: Consumer<AuthProvider>(
        builder: (context, auth, _) {
          switch (auth.status) {
            case AuthStatus.initializing:
              return const Scaffold(body: Center(child: CircularProgressIndicator()));
            case AuthStatus.signedIn:
              return const HomeShell();
            case AuthStatus.signedOut:
              return const LoginScreen();
          }
        },
      ),
    );
  }
}
