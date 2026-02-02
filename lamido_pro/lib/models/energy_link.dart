class EnergyLink {
  final String userId;
  int score; // 0..100
  int reads;
  int replies;
  int minutes;

  EnergyLink({
    required this.userId,
    this.score = 0,
    this.reads = 0,
    this.replies = 0,
    this.minutes = 0,
  });
}
