class AppUserProfile {
  final String uid;
  final String name;
  final String email;
  final String role;
  final String employeeId;
  final String dispatcherPhone;

  const AppUserProfile({
    required this.uid,
    required this.name,
    required this.email,
    required this.role,
    required this.employeeId,
    this.dispatcherPhone = 'Не указан',
  });

  factory AppUserProfile.fromMap(
      String uid,
      Map<String, dynamic> data,
      ) {
    return AppUserProfile(
      uid: uid,
      name: data['name'] as String? ?? 'Пользователь',
      email: data['email'] as String? ?? '',
      role: data['role'] as String? ?? '',
      employeeId: data['employeeId'] as String? ?? 'Не указан',
      dispatcherPhone:
      data['dispatcherPhone'] as String? ?? 'Не указан',
    );
  }

  String get initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();

    if (parts.isEmpty) return 'П';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();

    return '${parts[0].substring(0, 1)}${parts[1].substring(0, 1)}'
        .toUpperCase();
  }
}
