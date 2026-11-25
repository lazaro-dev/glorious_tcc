import 'package:glorious_tcc/core/routes/app_routes.dart';
import 'package:glorious_tcc/core/services/session_service.dart';
import 'package:glorious_tcc/features/auth/pages/login_page.dart';
import 'package:glorious_tcc/features/auth/pages/register_page.dart';
import 'package:glorious_tcc/features/home/pages/home_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';


class AuthRouteGuard {
  static Route<dynamic>? onGenerateRoute(RouteSettings settings) {
    final protectedRoutes = [
      AppRoutes.home,
    ];

    final isProtectedRoute = protectedRoutes.contains(settings.name);

    return MaterialPageRoute(
      settings: settings,
      builder: (context) {
        final sessionService = context.read<SessionService>();

        if (isProtectedRoute && !sessionService.isAuthenticated) {
          return const LoginPage();
        }

        return _resolveRoute(settings);
      },
    );
  }

  static Widget _resolveRoute(RouteSettings settings) {
    switch (settings.name) {
      case AppRoutes.login:
        return const LoginPage();

      case AppRoutes.register:
        return const RegisterPage();

      case AppRoutes.home:
        return const HomePage();

      default:
        return const Scaffold(
          body: Center(
            child: Text('Página não encontrada.'),
          ),
        );
    }
  }
}