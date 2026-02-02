class Post {
  final String id;
  final String userId;
  final String content;
  final DateTime createdAt;

  const Post({
    required this.id,
    required this.userId,
    required this.content,
    required this.createdAt,
  });
}
