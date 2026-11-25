import 'package:glorious_tcc/app/app_dependencies.dart';
import 'package:glorious_tcc/core/routes/auth_route_guard.dart';
import 'package:glorious_tcc/core/services/app_startup_service.dart';
import 'package:glorious_tcc/core/services/session_service.dart';
import 'package:glorious_tcc/features/auth/pages/login_page.dart';
import 'package:glorious_tcc/features/home/pages/home_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';


class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: AppDependencies.providers,
      child: MaterialApp(
        title: 'Glorious',
        debugShowCheckedModeBanner: false,
        onGenerateRoute: AuthRouteGuard.onGenerateRoute,
        home: const AppStartupGate(),
      ),
    );
  }
}

class AppStartupGate extends StatelessWidget {
  const AppStartupGate({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AppStartupService>(
      builder: (context, startupService, child) {
        if (startupService.status == AppStartupStatus.initializing) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (startupService.status == AppStartupStatus.error) {
          return Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Não foi possível inicializar a aplicação.',
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: startupService.retry,
                    child: const Text('Tentar novamente'),
                  ),
                ],
              ),
            ),
          );
        }

        return Consumer<SessionService>(
          builder: (context, sessionService, child) {
            return sessionService.isAuthenticated
                ? const HomePage()
                : const LoginPage();
          },
        );
      },
    );
  }
}