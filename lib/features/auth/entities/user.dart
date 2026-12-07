
class User {
  final String uuid;
  final String? name;
  final String email;
  final DateTime createdAt;

  const User({
    required this.uuid,
    required this.name,
    required this.email,
    required this.createdAt,
  });
}
