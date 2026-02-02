import '../models/app_user.dart';
import '../models/post.dart';
import '../models/energy_link.dart';
import '../engine/energy_engine.dart';

class SeedData {
  static const users = <AppUser>[
    AppUser(id: 'u1', name: 'Emma Wilson'),
    AppUser(id: 'u2', name: 'Alex Johnson'),
    AppUser(id: 'u3', name: 'Sarah Chen'),
  ];

  static final links = <EnergyLink>[
    EnergyLink(userId: 'u1', reads: 10, replies: 6, minutes: 25),
    EnergyLink(userId: 'u2', reads: 6, replies: 2, minutes: 10),
    EnergyLink(userId: 'u3', reads: 2, replies: 0, minutes: 3),
  ]..forEach((l) => l.score = EnergyEngine.computeScore(l));

  static final posts = <Post>[
    Post(
      id: 'p1',
      userId: 'u1',
      content: 'New design moodboard 🎨✨',
      createdAt: DateTime.now(),
    ),
    Post(
      id: 'p2',
      userId: 'u2',
      content: 'Working on something big 🚀',
      createdAt: DateTime.now().subtract(const Duration(minutes: 15)),
    ),
    Post(
      id: 'p3',
      userId: 'u3',
      content: 'Hello LAMIDO Pro 🌙',
      createdAt: DateTime.now().subtract(const Duration(hours: 1)),
    ),
  ];
}
