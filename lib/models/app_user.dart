class AppUser {
  final int id;
  final String name;
  final String email;
  final String password;
  final String role;

  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.password,
    required this.role,
  });
}