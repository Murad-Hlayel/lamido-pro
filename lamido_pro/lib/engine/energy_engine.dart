import '../models/energy_link.dart';

class EnergyEngine {
  // معادلة بسيطة كبداية (نطوّرها لاحقًا)
  static int computeScore(EnergyLink link) {
    final raw = (link.reads * 2) + (link.replies * 6) + (link.minutes);
    // ضغط النتيجة ضمن 0..100
    final score = raw.clamp(0, 100);
    return score;
  }

  static String circleOf(int score) {
    if (score >= 70) return 'Inner';
    if (score >= 35) return 'Warm';
    return 'Cold';
  }
}
