class AppUser {
  final String id;
  final String name;
  final String avatarUrl; // لاحقًا
  final String status;

  const AppUser({
    required this.id,
    required this.name,
    this.avatarUrl = '',
    this.status = 'Online',
  });
}
