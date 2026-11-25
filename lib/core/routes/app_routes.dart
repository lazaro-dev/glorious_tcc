class AppRoutes {
  static const String login = '/login';
  static const String register = '/register';
  static const String home = '/home';

  static const List<String> publicRoutes = [
    login,
    register,
  ];

  static const List<String> protectedRoutes = [
    home,
  ];
}