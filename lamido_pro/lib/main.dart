// ===============================
// LAMIDO (FULL CODE) — with Media Posts (Image/Video)
// ✅ Keeps all old features (posts, likes, comments sheet, mentions, search, profile, local save)
// ✅ NEW: Attach Image/Video when creating a post (gallery pick) + show it in feed
//
// IMPORTANT (pubspec.yaml):
// dependencies:
//   image_picker: ^1.0.7
//   video_player: ^2.8.2
//   share_plus: ^7.2.2
//   shared_preferences: ^2.2.2
//
// Then run:
// flutter pub get
//
// ANDROID 13+ (IMPORTANT):
// In android/app/src/main/AndroidManifest.xml add inside <manifest> (not inside <application>):
// <uses-permission android:name="android.permission.READ_MEDIA_IMAGES"/>
// <uses-permission android:name="android.permission.READ_MEDIA_VIDEO"/>
//
// For Android <=12 add:
// <uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" android:maxSdkVersion="32"/>
//
// iOS (Info.plist) add:
// NSPhotoLibraryUsageDescription = "We need access to pick images/videos for posts."
// ===============================

import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

void main() {
  runApp(const LamidoApp());
}

class LamidoApp extends StatelessWidget {
  const LamidoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'LAMIDO',
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorSchemeSeed: const Color(0xFF1E5BFF),
      ),
      home: const HomePage(),
    );
  }
}

/* =======================
   GLASS CONTAINER
======================= */
class Glass extends StatelessWidget {
  final Widget child;

  const Glass({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.18),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

/* =======================
   HOME PAGE
======================= */
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  // ✅ controller for creating real post
  final TextEditingController _postCtrl = TextEditingController();

  // ✅ SEARCH (Upgraded)
  final TextEditingController _searchCtrl = TextEditingController();
  bool _isSearching = false;
  String _searchQuery = '';
  final List<String> _recentSearches = [];

  // ✅ MEDIA PICKER (NEW)
  final ImagePicker _picker = ImagePicker();
  String? _pendingMediaType; // 'image' | 'video' | null
  String? _pendingMediaPath; // file path
  bool _pickingMedia = false;

  // ✅ LOCAL STORAGE KEYS
  static const String _kPostsKey = 'lamido_posts_v1';
  static const String _kRecentSearchesKey = 'lamido_recent_searches_v1';

  static const _bg = LinearGradient(
    colors: [
      Color(0xFF0A1FFF),
      Color(0xFF00115A),
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // ✅ Posts (now include "user" for searching)
  final List<Map<String, dynamic>> _posts = [
    {
      'id': 'p1',
      'user': 'murad.lamido',
      'text': "Welcome to LAMIDO ⚡",
      'likes': 12,
      'liked': false,
      'comments': <dynamic>[],
      'reactions': <String, int>{'❤️': 0, '😂': 0, '🔥': 0, '👏': 0, '😮': 0},
      'myReaction': null,
      'shares': 0,
      'ts': DateTime.now().millisecondsSinceEpoch,
      // NEW media fields
      'mediaType': null, // 'image' | 'video'
      'mediaPath': null, // String path
    },
    {
      'id': 'p2',
      'user': 'emma.w',
      'text': "Electric blue modern UI",
      'likes': 4,
      'liked': false,
      'comments': <dynamic>[],
      'reactions': <String, int>{'❤️': 0, '😂': 0, '🔥': 0, '👏': 0, '😮': 0},
      'myReaction': null,
      'shares': 0,
      'ts': DateTime.now().millisecondsSinceEpoch,
      'mediaType': null,
      'mediaPath': null,
    },
    {
      'id': 'p3',
      'user': 'lamido.team',
      'text': "Real social energy platform",
      'likes': 27,
      'liked': true,
      'comments': <dynamic>[],
      'reactions': <String, int>{'❤️': 0, '😂': 0, '🔥': 0, '👏': 0, '😮': 0},
      'myReaction': null,
      'shares': 0,
      'ts': DateTime.now().millisecondsSinceEpoch,
      'mediaType': null,
      'mediaPath': null,
    },
  ];

  @override
  void initState() {
    super.initState();

    // ✅ LOAD LOCAL DATA (posts + recent searches)
    Future.microtask(() async {
      await _loadLocal();
    });

    // ✅ SEARCH LISTENER
    _searchCtrl.addListener(() {
      final q = _searchCtrl.text;
      if (!mounted) return;
      setState(() => _searchQuery = q);
    });
  }

  @override
  void dispose() {
    _postCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  /* =======================
     LOCAL SAVE/LOAD
  ======================= */

  Future<void> _saveLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // Ensure everything is JSON-safe
      final safePosts = _posts.map((p) => _sanitizeJson(p)).toList();
      await prefs.setString(_kPostsKey, jsonEncode(safePosts));
      await prefs.setStringList(_kRecentSearchesKey, List<String>.from(_recentSearches));
    } catch (_) {
      // keep silent in demo
    }
  }

  Future<void> _loadLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Recent searches
      final rs = prefs.getStringList(_kRecentSearchesKey);
      if (rs != null) {
        _recentSearches
          ..clear()
          ..addAll(rs.where((e) => e.trim().isNotEmpty));
      }

      // Posts
      final raw = prefs.getString(_kPostsKey);
      if (raw == null || raw.trim().isEmpty) {
        if (mounted) setState(() {});
        return;
      }

      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        if (mounted) setState(() {});
        return;
      }

      final loaded = <Map<String, dynamic>>[];
      for (final item in decoded) {
        if (item is Map) {
          loaded.add(_normalizePost(Map<String, dynamic>.from(item)));
        }
      }

      if (loaded.isNotEmpty && mounted) {
        setState(() {
          _posts
            ..clear()
            ..addAll(loaded);
        });
      } else {
        if (mounted) setState(() {});
      }
    } catch (_) {
      if (mounted) setState(() {});
    }
  }

  Map<String, dynamic> _sanitizeJson(Map<String, dynamic> p) {
    // Convert any nested Maps/Lists to JSON-safe ones + ensure int maps are int
    final out = <String, dynamic>{};

    out['id'] = (p['id'] ?? '').toString();
    out['user'] = (p['user'] ?? 'user').toString();
    out['text'] = (p['text'] ?? '').toString();
    out['likes'] = (p['likes'] is int) ? p['likes'] : int.tryParse('${p['likes']}') ?? 0;
    out['liked'] = (p['liked'] is bool) ? p['liked'] : false;
    out['shares'] = (p['shares'] is int) ? p['shares'] : int.tryParse('${p['shares']}') ?? 0;
    out['ts'] = (p['ts'] is int) ? p['ts'] : int.tryParse('${p['ts']}') ?? DateTime.now().millisecondsSinceEpoch;
    out['edited'] = (p['edited'] is bool) ? p['edited'] : null;

    // ✅ NEW: Media fields
    final mt = (p['mediaType'] ?? '').toString().trim();
    out['mediaType'] = (mt == 'image' || mt == 'video') ? mt : null;
    final mp = (p['mediaPath'] ?? '').toString().trim();
    out['mediaPath'] = mp.isEmpty ? null : mp;

    // Post reactions
    final pr = (p['reactions'] as Map?) ?? {};
    final prSafe = <String, int>{};
    for (final e in pr.entries) {
      prSafe['${e.key}'] = (e.value is int) ? e.value : int.tryParse('${e.value}') ?? 0;
    }
    out['reactions'] = prSafe;
    out['myReaction'] = p['myReaction'];

    // Comments (keep as list of map)
    final rawComments = (p['comments'] as List?) ?? const [];
    final migrated = _PostCommentCodec.migrate(rawComments.cast<dynamic>());
    out['comments'] = migrated.map((c) => _sanitizeComment(c)).toList();

    return out;
  }

  Map<String, dynamic> _sanitizeComment(Map<String, dynamic> c) {
    final out = <String, dynamic>{};
    out['id'] = (c['id'] ?? _PostCommentCodec.newId()).toString();
    out['text'] = (c['text'] ?? '').toString();
    out['user'] = (c['user'] ?? 'murad.lamido').toString();
    out['ts'] = (c['ts'] is int) ? c['ts'] : int.tryParse('${c['ts']}') ?? DateTime.now().millisecondsSinceEpoch;
    out['parentId'] = c['parentId'];
    out['myReaction'] = c['myReaction'];
    out['deleted'] = (c['deleted'] is bool) ? c['deleted'] : false;
    out['edited'] = (c['edited'] is bool) ? c['edited'] : null;

    final r = (c['reactions'] as Map?) ?? {};
    final rs = <String, int>{};
    for (final e in r.entries) {
      rs['${e.key}'] = (e.value is int) ? e.value : int.tryParse('${e.value}') ?? 0;
    }
    out['reactions'] = rs;

    return out;
  }

  Map<String, dynamic> _normalizePost(Map<String, dynamic> p) {
    // Ensure required keys exist (for old stored versions)
    p['id'] ??= 'p${DateTime.now().microsecondsSinceEpoch}';
    p['user'] ??= 'user';
    p['text'] ??= '';
    p['likes'] = (p['likes'] is int) ? p['likes'] : int.tryParse('${p['likes']}') ?? 0;
    p['liked'] = (p['liked'] is bool) ? p['liked'] : false;
    p['shares'] = (p['shares'] is int) ? p['shares'] : int.tryParse('${p['shares']}') ?? 0;
    p['ts'] = (p['ts'] is int) ? p['ts'] : int.tryParse('${p['ts']}') ?? DateTime.now().millisecondsSinceEpoch;

    // ✅ NEW: Media fields
    final mt = (p['mediaType'] ?? '').toString().trim();
    p['mediaType'] = (mt == 'image' || mt == 'video') ? mt : null;
    final mp = (p['mediaPath'] ?? '').toString().trim();
    p['mediaPath'] = mp.isEmpty ? null : mp;

    p['reactions'] ??= <String, int>{'❤️': 0, '😂': 0, '🔥': 0, '👏': 0, '😮': 0};
    if (p['reactions'] is Map) {
      final fixed = <String, int>{'❤️': 0, '😂': 0, '🔥': 0, '👏': 0, '😮': 0};
      for (final e in (p['reactions'] as Map).entries) {
        fixed['${e.key}'] = (e.value is int) ? e.value : int.tryParse('${e.value}') ?? 0;
      }
      p['reactions'] = fixed;
    }

    // Comments
    final rawComments = (p['comments'] as List?)?.cast<dynamic>() ?? <dynamic>[];
    p['comments'] = _PostCommentCodec.migrate(rawComments);

    return p;
  }

  /* =======================
     POSTS ACTIONS
  ======================= */

  // ✅ NEW: Pick Image
  Future<void> _pickImage() async {
    if (_pickingMedia) return;
    setState(() => _pickingMedia = true);
    try {
      final x = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (!mounted) return;
      if (x == null) {
        setState(() => _pickingMedia = false);
        return;
      }
      setState(() {
        _pendingMediaType = 'image';
        _pendingMediaPath = x.path;
        _pickingMedia = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _pickingMedia = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر اختيار الصورة.')),
      );
    }
  }

  // ✅ NEW: Pick Video
  Future<void> _pickVideo() async {
    if (_pickingMedia) return;
    setState(() => _pickingMedia = true);
    try {
      final x = await _picker.pickVideo(
        source: ImageSource.gallery,
      );
      if (!mounted) return;
      if (x == null) {
        setState(() => _pickingMedia = false);
        return;
      }
      setState(() {
        _pendingMediaType = 'video';
        _pendingMediaPath = x.path;
        _pickingMedia = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _pickingMedia = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر اختيار الفيديو.')),
      );
    }
  }

  void _clearPendingMedia() {
    setState(() {
      _pendingMediaType = null;
      _pendingMediaPath = null;
    });
  }

  // ✅ create post (local demo)
  void _createPost() {
    final text = _postCtrl.text.trim();
    final hasMedia =
        (_pendingMediaPath != null && (_pendingMediaType == 'image' || _pendingMediaType == 'video'));

    if (text.isEmpty && !hasMedia) return;

    final newPost = <String, dynamic>{
      'id': 'p${DateTime.now().microsecondsSinceEpoch}',
      'user': 'murad.lamido',
      'text': text,
      'likes': 0,
      'liked': false,
      'comments': <dynamic>[],
      'reactions': <String, int>{'❤️': 0, '😂': 0, '🔥': 0, '👏': 0, '😮': 0},
      'myReaction': null,
      'shares': 0,
      'ts': DateTime.now().millisecondsSinceEpoch,

      // ✅ NEW
      'mediaType': hasMedia ? _pendingMediaType : null,
      'mediaPath': hasMedia ? _pendingMediaPath : null,
    };

    setState(() {
      _posts.insert(0, newPost);
      _postCtrl.clear();
      _pendingMediaType = null;
      _pendingMediaPath = null;
    });

    _saveLocal(); // ✅ SAVE

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم نشر المنشور ✅')),
    );
  }

  void _toggleLike(int index) {
    setState(() {
      final liked = _posts[index]['liked'] as bool;
      int likes = _posts[index]['likes'] as int;

      if (liked) {
        likes = (likes - 1).clamp(0, 1000000000);
      } else {
        likes = likes + 1;
      }

      _posts[index]['liked'] = !liked;
      _posts[index]['likes'] = likes;
    });

    _saveLocal(); // ✅ SAVE
  }

  void _openPostCommentsSheet(int index) {
    final text = _posts[index]['text'] as String;

    final raw = (_posts[index]['comments'] as List<dynamic>?) ?? <dynamic>[];
    final migrated = _PostCommentCodec.migrate(raw);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return _PostCommentsSheet(
          title: "Comments • Post",
          subtitle: text,
          initialComments: migrated,
          highlightQuery: _searchQuery,
          onChange: (newList) {
            setState(() {
              _posts[index]['comments'] = newList;
            });
            _saveLocal(); // ✅ SAVE (comments change)
          },
        );
      },
    );
  }

  int _commentCount(int index) {
    final raw = (_posts[index]['comments'] as List<dynamic>?) ?? <dynamic>[];
    final migrated = _PostCommentCodec.migrate(raw);
    return migrated.length;
  }

  // ✅ Edit post
  Future<void> _editPost(int index) async {
    final initial = (_posts[index]['text'] as String?) ?? '';
    final ctrl = TextEditingController(text: initial);

    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final bottom = MediaQuery.of(ctx).viewInsets.bottom;
        return Padding(
          padding: EdgeInsets.only(bottom: bottom),
          child: Glass(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Edit post',
                    style: TextStyle(
                      color: Color(0xFFFFD700),
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: ctrl,
                    maxLines: null,
                    decoration: InputDecoration(
                      hintText: 'Update your post...',
                      hintStyle: const TextStyle(color: Colors.white70),
                      filled: true,
                      fillColor: Colors.white.withValues(alpha: 0.06),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: Color(0xFFFFD700), width: 1.2),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    style: const TextStyle(color: Colors.white),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _MiniButton(
                          label: 'Cancel',
                          icon: Icons.close,
                          tone: _MiniTone.neutral,
                          onTap: () => Navigator.of(ctx).pop(null),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _MiniButton(
                          label: 'Save',
                          icon: Icons.check,
                          tone: _MiniTone.gold,
                          onTap: () => Navigator.of(ctx).pop(ctrl.text.trim()),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (result == null) return;
    if (result.trim().isEmpty) return;

    setState(() {
      _posts[index]['text'] = result.trim();
      _posts[index]['edited'] = true;
    });

    _saveLocal(); // ✅ SAVE

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Post updated ✅')),
    );
  }

  // ✅ Delete post
  Future<void> _deletePost(int index) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: const Color(0xFF0B0F2A),
          title: const Text('Delete post?', style: TextStyle(color: Colors.white)),
          content: const Text(
            'This will remove the post from the feed (local demo).',
            style: TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel', style: TextStyle(color: Colors.white70)),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text(
                'Delete',
                style: TextStyle(color: Color(0xFFFFD700), fontWeight: FontWeight.w900),
              ),
            ),
          ],
        );
      },
    );

    if (ok != true) return;

    setState(() {
      _posts.removeAt(index);
    });

    _saveLocal(); // ✅ SAVE

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Post deleted 🗑️')),
    );
  }

  // ✅ More menu for post (edit/delete)
  void _openPostMenu(int index) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Glass(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.edit, color: Colors.white),
                  title: const Text('Edit post', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                  onTap: () => Navigator.of(ctx).pop('edit'),
                ),
                ListTile(
                  leading: const Icon(Icons.delete_outline, color: Color(0xFFFFD700)),
                  title: const Text(
                    'Delete post',
                    style: TextStyle(color: Color(0xFFFFD700), fontWeight: FontWeight.w900),
                  ),
                  onTap: () => Navigator.of(ctx).pop('delete'),
                ),
                const SizedBox(height: 4),
              ],
            ),
          ),
        );
      },
    );

    if (action == 'edit') {
      await _editPost(index);
    } else if (action == 'delete') {
      await _deletePost(index);
    }
  }

  void _sharePost(int index) {
    final text = (_posts[index]['text'] as String?) ?? '';
    final mediaType = (_posts[index]['mediaType'] as String?) ?? '';
    final mediaPath = (_posts[index]['mediaPath'] as String?) ?? '';

    // Share text + (optional) media path as a demo hint
    final shareText = (mediaType.isNotEmpty && mediaPath.isNotEmpty) ? '$text\n\n[$mediaType]: $mediaPath' : text;

    if (shareText.trim().isEmpty) return;

    Share.share(shareText);

    setState(() {
      final cur = (_posts[index]['shares'] as int?) ?? 0;
      _posts[index]['shares'] = cur + 1;
    });

    _saveLocal(); // ✅ SAVE (share count)
  }

  // ✅ SEARCH helpers
  void _startSearch() {
    setState(() {
      _isSearching = true;
      _searchCtrl.text = _searchQuery;
    });
  }

  void _stopSearch() {
    final q = _searchQuery.trim();
    if (q.isNotEmpty) {
      _recentSearches.removeWhere((e) => e.toLowerCase() == q.toLowerCase());
      _recentSearches.insert(0, q);
      if (_recentSearches.length > 10) _recentSearches.removeLast();
      _saveLocal(); // ✅ SAVE (recent searches)
    }

    setState(() {
      _isSearching = false;
      _searchQuery = '';
      _searchCtrl.clear();
    });
  }

  String _commentsSearchBlob(List<dynamic>? raw) {
    if (raw == null) return '';
    final migrated = _PostCommentCodec.migrate(raw);
    final buf = StringBuffer();
    for (final c in migrated) {
      final u = (c['user'] as String?) ?? '';
      final t = (c['text'] as String?) ?? '';
      if (u.isNotEmpty) buf.write(' @$u ');
      if (t.isNotEmpty) buf.write(' $t ');
    }
    return buf.toString();
  }

  String _postSearchBlob(Map<String, dynamic> post) {
    final user = (post['user'] as String?) ?? '';
    final text = (post['text'] as String?) ?? '';
    final comments = _commentsSearchBlob((post['comments'] as List<dynamic>?));
    return '@$user $text $comments';
  }

  bool _matchesSearch(Map<String, dynamic> post) {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return true;

    final blob = _postSearchBlob(post).toLowerCase();
    return blob.contains(q);
  }

  List<int> _filteredPostIndices() {
    final out = <int>[];
    for (int i = 0; i < _posts.length; i++) {
      if (_matchesSearch(_posts[i])) out.add(i);
    }
    return out;
  }

  List<String> _buildSearchSuggestions() {
    final suggestions = <String>[];

    for (final r in _recentSearches.take(5)) {
      if (r.trim().isNotEmpty) suggestions.add(r.trim());
    }

    final users = <String>{};
    for (final p in _posts) {
      final u = (p['user'] as String?) ?? '';
      if (u.trim().isNotEmpty) users.add('@${u.trim()}');

      final raw = (p['comments'] as List<dynamic>?);
      final migrated = _PostCommentCodec.migrate(raw ?? const []);
      for (final c in migrated) {
        final cu = (c['user'] as String?) ?? '';
        if (cu.trim().isNotEmpty) users.add('@${cu.trim()}');
      }
    }
    for (final u in users.take(6)) {
      suggestions.add(u);
    }

    final freq = <String, int>{};
    String clean(String s) => s.replaceAll(RegExp(r'[^\u0600-\u06FFA-Za-z0-9@._-]+'), ' ');
    void addWords(String text) {
      final parts = clean(text).split(RegExp(r'\s+'));
      for (final w0 in parts) {
        final w = w0.trim();
        if (w.isEmpty) continue;
        if (w.length < 3) continue;
        if (w.startsWith('@')) continue;
        final key = w.toLowerCase();
        freq[key] = (freq[key] ?? 0) + 1;
      }
    }

    for (final p in _posts) {
      addWords((p['text'] as String?) ?? '');
      final raw = (p['comments'] as List<dynamic>?);
      final migrated = _PostCommentCodec.migrate(raw ?? const []);
      for (final c in migrated) {
        addWords((c['text'] as String?) ?? '');
      }
    }

    final topWords = freq.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    for (final e in topWords.take(6)) {
      suggestions.add(e.key);
    }

    final out = <String>[];
    final seen = <String>{};
    for (final s in suggestions) {
      final key = s.toLowerCase();
      if (seen.contains(key)) continue;
      seen.add(key);
      out.add(s);
    }

    final q = _searchQuery.trim();
    if (q.isNotEmpty) {
      out.removeWhere((x) => x.toLowerCase() == q.toLowerCase());
      out.insert(0, q);
    }

    return out.take(10).toList(growable: false);
  }

  void _applySuggestion(String s) {
    final v = s.trim();
    _searchCtrl.text = v;
    _searchCtrl.selection = TextSelection.collapsed(offset: v.length);
  }

  // ✅ open profile by username (used everywhere)
  void _openProfile(String username) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ProfilePage(username: username)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: _bg),
        child: SafeArea(
          child: Column(
            children: [
              _header(context),
              if (_isSearching) _searchSuggestionsBar(),
              _stories(context),
              _statsRow(),
              _composer(context),
              const SizedBox(height: 10),
              Expanded(child: _feed()),
            ],
          ),
        ),
      ),
    );
  }

  // ✅ HEADER + SEARCH (Upgraded)
  Widget _header(BuildContext context) {
    final indices = _filteredPostIndices();
    final total = _posts.length;
    final shown = indices.length;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Glass(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              if (!_isSearching)
                const Text(
                  "LAMIDO",
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                    color: Color(0xFFFFD700),
                  ),
                )
              else
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    autofocus: true,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                    decoration: InputDecoration(
                      hintText: 'ابحث داخل المستخدم + المنشور + التعليقات...',
                      hintStyle: const TextStyle(color: Colors.white70),
                      border: InputBorder.none,
                      prefixIcon: const Icon(Icons.search, color: Colors.white70),
                      suffixIcon: IconButton(
                        tooltip: 'Clear',
                        onPressed: () => _searchCtrl.clear(),
                        icon: const Icon(Icons.close, color: Colors.white70),
                      ),
                    ),
                  ),
                ),
              if (!_isSearching) const Spacer(),
              if (!_isSearching)
                IconButton(
                  icon: const Icon(Icons.search, color: Colors.white),
                  onPressed: _startSearch,
                )
              else
                IconButton(
                  tooltip: 'Close search',
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: _stopSearch,
                ),
              if (!_isSearching)
                IconButton(
                  icon: const Icon(Icons.notifications_none, color: Colors.white),
                  onPressed: () {},
                ),
              if (!_isSearching)
                IconButton(
                  icon: const Icon(Icons.person_outline, color: Colors.white),
                  onPressed: () {
                    _openProfile('murad.lamido');
                  },
                ),
              if (_isSearching)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Text(
                    '$shown/$total',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.75),
                      fontWeight: FontWeight.w900,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ✅ Suggestions bar (NEW)
  Widget _searchSuggestionsBar() {
    final items = _buildSearchSuggestions();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Glass(
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.auto_awesome, color: Color(0xFFFFD700), size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _searchQuery.trim().isEmpty ? 'اقتراحات بحث' : 'اقتراحات لـ "${_searchQuery.trim()}"',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFFFFD700),
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (items.isEmpty)
                Text(
                  'لا توجد اقتراحات بعد…',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontWeight: FontWeight.w700),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final s in items)
                      InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () => _applySuggestion(s),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                s.startsWith('@') ? Icons.person : Icons.search,
                                size: 16,
                                color: Colors.white70,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                s,
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stories(BuildContext context) {
    return const SizedBox(height: 112);
  }

  Widget _statsRow() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          _StatBox(title: "Energy", value: "120"),
          _StatBox(title: "Trust", value: "78%"),
          _StatBox(title: "Rooms", value: "5"),
        ],
      ),
    );
  }

  // ✅ COMPOSER (updated with media attach)
  Widget _composer(BuildContext context) {
    final hasMedia = _pendingMediaPath != null && (_pendingMediaType == 'image' || _pendingMediaType == 'video');

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Glass(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Row(
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () {
                      _openProfile('murad.lamido');
                    },
                    child: const CircleAvatar(
                      backgroundColor: Color(0xFF1E5BFF),
                      child: Icon(Icons.person, color: Colors.white),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _postCtrl,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(
                        hintText: "What's happening? (اكتب @ لذكر حساب)",
                        hintStyle: TextStyle(color: Colors.white70),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Image',
                    onPressed: _pickingMedia ? null : _pickImage,
                    icon: Icon(
                      Icons.image_outlined,
                      color: _pickingMedia ? Colors.white38 : Colors.white,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Video',
                    onPressed: _pickingMedia ? null : _pickVideo,
                    icon: Icon(
                      Icons.videocam_outlined,
                      color: _pickingMedia ? Colors.white38 : Colors.white,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Send',
                    icon: const Icon(Icons.send, color: Color(0xFFFFD700)),
                    onPressed: _createPost,
                  ),
                ],
              ),

              // ✅ NEW: Media preview
              if (hasMedia) ...[
                const SizedBox(height: 10),
                _PendingMediaPreview(
                  type: _pendingMediaType!,
                  path: _pendingMediaPath!,
                  onRemove: _clearPendingMedia,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _feed() {
    final indices = _filteredPostIndices();

    if (_isSearching && _searchQuery.trim().isNotEmpty && indices.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Glass(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Icon(Icons.search_off, color: Colors.white70),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'لا توجد نتائج لـ "${_searchQuery.trim()}"',
                    style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: indices.length,
      itemBuilder: (context, pos) {
        final i = indices[pos];
        final text = (_posts[i]['text'] as String?) ?? '';
        final likes = (_posts[i]['likes'] as int?) ?? 0;
        final liked = (_posts[i]['liked'] as bool?) ?? false;
        final commentCount = _commentCount(i);
        final edited = (_posts[i]['edited'] as bool?) == true;

        final postUser = (_posts[i]['user'] as String?) ?? 'user';
        final displayName = postUser.split('.').first;
        final avatarLetter = displayName.isNotEmpty ? displayName.characters.first.toUpperCase() : 'U';

        final mediaType = (_posts[i]['mediaType'] as String?) ?? '';
        final mediaPath = (_posts[i]['mediaPath'] as String?) ?? '';
        final hasMedia = (mediaType == 'image' || mediaType == 'video') && mediaPath.trim().isNotEmpty;

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Glass(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: const Color(0xFF1E5BFF),
                        child: Text(avatarLetter, style: const TextStyle(color: Colors.white)),
                      ),
                      const SizedBox(width: 8),

                      // ✅ Tap username -> ProfilePage(username: postUser)
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => _openProfile(postUser),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: _HighlightText(
                              text: '@$postUser',
                              query: _isSearching ? _searchQuery : '',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                              highlightStyle: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Color(0xFFFFD700),
                                backgroundColor: Color(0x33FFD700),
                              ),
                              maxLines: 1,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(width: 8),
                      const Text("2m", style: TextStyle(color: Colors.white70)),
                      const SizedBox(width: 6),
                      IconButton(
                        tooltip: 'More',
                        icon: const Icon(Icons.more_horiz, color: Colors.white70),
                        onPressed: () => _openPostMenu(i),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  if (text.trim().isNotEmpty)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _HighlightText(
                            text: text,
                            query: _isSearching ? _searchQuery : '',
                            style: const TextStyle(color: Colors.white),
                            highlightStyle: const TextStyle(
                              color: Color(0xFFFFD700),
                              fontWeight: FontWeight.w900,
                              backgroundColor: Color(0x33FFD700),
                            ),
                          ),
                        ),
                        if (edited)
                          Padding(
                            padding: const EdgeInsets.only(left: 8, top: 2),
                            child: Text(
                              'edited',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.45),
                                fontWeight: FontWeight.w800,
                                fontSize: 11,
                              ),
                            ),
                          ),
                      ],
                    ),

                  if (hasMedia) ...[
                    const SizedBox(height: 10),
                    _PostMediaView(
                      type: mediaType,
                      path: mediaPath,
                    ),
                  ],

                  const SizedBox(height: 10),
                  Row(
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(99),
                        onTap: () => _toggleLike(i),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                          child: Row(
                            children: [
                              Icon(
                                liked ? Icons.favorite : Icons.favorite_border,
                                size: 20,
                                color: liked ? const Color(0xFFFFD700) : Colors.white,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                likes.toString(),
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        borderRadius: BorderRadius.circular(99),
                        onTap: () => _openPostCommentsSheet(i),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                          child: Row(
                            children: [
                              const Icon(Icons.mode_comment_outlined, size: 20, color: Colors.white),
                              const SizedBox(width: 6),
                              Text(
                                commentCount.toString(),
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.share_outlined, size: 20, color: Colors.white),
                        onPressed: () => _sharePost(i),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/* =======================
   MEDIA PREVIEW (NEW)
======================= */
class _PendingMediaPreview extends StatelessWidget {
  final String type; // image|video
  final String path;
  final VoidCallback onRemove;

  const _PendingMediaPreview({
    required this.type,
    required this.path,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final exists = File(path).existsSync();

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Row(
        children: [
          if (type == 'image')
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: 72,
                height: 54,
                color: Colors.black.withValues(alpha: 0.25),
                child: exists
                    ? Image.file(
                        File(path),
                        fit: BoxFit.cover,
                      )
                    : const Center(child: Icon(Icons.broken_image_outlined, color: Colors.white70)),
              ),
            )
          else
            Container(
              width: 72,
              height: 54,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
              ),
              child: const Center(
                child: Icon(Icons.play_circle_outline, color: Color(0xFFFFD700), size: 28),
              ),
            ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  type == 'image' ? 'Image attached' : 'Video attached',
                  style: const TextStyle(color: Color(0xFFFFD700), fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 4),
                Text(
                  path.split(Platform.pathSeparator).last,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Remove',
            onPressed: onRemove,
            icon: const Icon(Icons.close, color: Colors.white70),
          ),
        ],
      ),
    );
  }
}

/* =======================
   POST MEDIA VIEW (NEW)
======================= */
class _PostMediaView extends StatelessWidget {
  final String type; // image|video
  final String path;

  const _PostMediaView({
    required this.type,
    required this.path,
  });

  @override
  Widget build(BuildContext context) {
    final exists = File(path).existsSync();

    if (!exists) {
      return Container(
        height: 200,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
        ),
        child: const Text(
          'Media not found on device',
          style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w800),
        ),
      );
    }

    if (type == 'image') {
      return ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Container(
          color: Colors.black.withValues(alpha: 0.2),
          child: Image.file(
            File(path),
            fit: BoxFit.cover,
          ),
        ),
      );
    }

    // video
    return _VideoPlayerTile(path: path);
  }
}

/* =======================
   VIDEO PLAYER TILE (NEW)
======================= */
class _VideoPlayerTile extends StatefulWidget {
  final String path;

  const _VideoPlayerTile({required this.path});

  @override
  State<_VideoPlayerTile> createState() => _VideoPlayerTileState();
}

class _VideoPlayerTileState extends State<_VideoPlayerTile> {
  VideoPlayerController? _controller;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final c = VideoPlayerController.file(File(widget.path));
      await c.initialize();
      c.setLooping(true);
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() {
        _controller = c;
        _ready = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _controller = null;
        _ready = false;
      });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _toggle() {
    final c = _controller;
    if (c == null) return;
    setState(() {
      if (c.value.isPlaying) {
        c.pause();
      } else {
        c.play();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.2),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (_ready && c != null)
              AspectRatio(
                aspectRatio: c.value.aspectRatio == 0 ? 16 / 9 : c.value.aspectRatio,
                child: VideoPlayer(c),
              )
            else
              SizedBox(
                height: 220,
                child: Center(
                  child: Text(
                    'Video preview unavailable',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            if (_ready && c != null)
              InkWell(
                onTap: _toggle,
                child: Container(
                  color: Colors.transparent,
                  alignment: Alignment.center,
                  child: Icon(
                    c.value.isPlaying ? Icons.pause_circle_outline : Icons.play_circle_outline,
                    size: 56,
                    color: const Color(0xFFFFD700).withValues(alpha: 0.9),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/* =======================
   HIGHLIGHT WIDGET (NEW)
======================= */
class _HighlightText extends StatelessWidget {
  final String text;
  final String query;
  final TextStyle style;
  final TextStyle highlightStyle;
  final int? maxLines;

  const _HighlightText({
    required this.text,
    required this.query,
    required this.style,
    required this.highlightStyle,
    this.maxLines,
  });

  @override
  Widget build(BuildContext context) {
    final q = query.trim();
    if (q.isEmpty) {
      return Text(
        text,
        style: style,
        maxLines: maxLines,
        overflow: maxLines == null ? TextOverflow.visible : TextOverflow.ellipsis,
      );
    }

    final spans = _buildSpans(text, q, style, highlightStyle);
    return RichText(
      maxLines: maxLines,
      overflow: maxLines == null ? TextOverflow.visible : TextOverflow.ellipsis,
      text: TextSpan(children: spans),
    );
  }

  static List<TextSpan> _buildSpans(
    String source,
    String query,
    TextStyle normal,
    TextStyle highlight,
  ) {
    String escape(String s) => s.replaceAllMapped(RegExp(r'[.*+?^${}()|[\]\\]'), (m) => '\\${m[0]}');

    final pattern = escape(query);
    final re = RegExp(pattern, caseSensitive: false);

    final matches = re.allMatches(source).toList(growable: false);
    if (matches.isEmpty) {
      return [TextSpan(text: source, style: normal)];
    }

    final out = <TextSpan>[];
    int last = 0;

    for (final m in matches) {
      if (m.start > last) {
        out.add(TextSpan(text: source.substring(last, m.start), style: normal));
      }
      out.add(TextSpan(text: source.substring(m.start, m.end), style: highlight));
      last = m.end;
    }

    if (last < source.length) {
      out.add(TextSpan(text: source.substring(last), style: normal));
    }

    return out;
  }
}

/* =======================
   PROFILE PAGE (NEW)
======================= */
class ProfilePage extends StatelessWidget {
  final String username;

  const ProfilePage({super.key, required this.username});

  static const _bg = LinearGradient(
    colors: [
      Color(0xFF0A1FFF),
      Color(0xFF00115A),
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  String get _avatarLetter {
    final t = username.trim();
    if (t.isEmpty) return "?";
    return t.characters.first.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: _bg),
        child: SafeArea(
          child: Column(
            children: [
              _topBar(context),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                  children: [
                    _profileCard(context),
                    const SizedBox(height: 12),
                    _quickStats(),
                    const SizedBox(height: 12),
                    _actions(context),
                    const SizedBox(height: 12),
                    _about(),
                    const SizedBox(height: 12),
                    _recentPosts(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Glass(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back, color: Colors.white),
              ),
              const SizedBox(width: 6),
              Text(
                username,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFFFFD700),
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Settings (demo)')),
                  );
                },
                icon: const Icon(Icons.settings_outlined, color: Colors.white),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _profileCard(BuildContext context) {
    return Glass(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              radius: 30,
              backgroundColor: const Color(0xFF1E5BFF),
              child: Text(
                _avatarLetter,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 20,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    username,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    "@${username.trim().isEmpty ? "user" : username.trim()}",
                    style: const TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    "Building electric-blue social energy ⚡",
                    style: TextStyle(color: Colors.white70, height: 1.25),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Edit profile (demo)')),
                );
              },
              icon: const Icon(Icons.edit, color: Color(0xFFFFD700)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _quickStats() {
    return const Row(
      children: [
        _StatBox(title: "Followers", value: "2.1K"),
        _StatBox(title: "Following", value: "180"),
        _StatBox(title: "Posts", value: "36"),
      ],
    );
  }

  Widget _actions(BuildContext context) {
    return Glass(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Expanded(
              child: _PrimaryButton(
                label: "Follow",
                icon: Icons.person_add_alt_1,
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Follow (demo)')),
                  );
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _PrimaryButton(
                label: "Message",
                icon: Icons.chat_bubble_outline,
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Message (demo)')),
                  );
                },
              ),
            ),
            const SizedBox(width: 10),
            IconButton(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Share profile (demo)')),
                );
              },
              icon: const Icon(Icons.share_outlined, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  Widget _about() {
    return Glass(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "About",
              style: TextStyle(
                fontWeight: FontWeight.w900,
                color: Color(0xFFFFD700),
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 10),
            _infoRow(Icons.location_on_outlined, "Jerusalem"),
            const SizedBox(height: 8),
            _infoRow(Icons.link_outlined, "lamido.app/${username.trim().isEmpty ? "user" : username.trim()}"),
            const SizedBox(height: 8),
            _infoRow(Icons.calendar_month_outlined, "Joined 2026"),
          ],
        ),
      ),
    );
  }

  Widget _recentPosts() {
    final demoPosts = const [
      "Just shipped a new glass UI ✨",
      "LAMIDO is getting faster 🚀",
      "Story reactions are live 😍🔥👏",
    ];

    return Glass(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Recent posts",
              style: TextStyle(
                fontWeight: FontWeight.w900,
                color: Color(0xFFFFD700),
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 10),
            ...demoPosts.map(
              (p) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 14,
                        backgroundColor: const Color(0xFF1E5BFF),
                        child: Text(
                          _avatarLetter,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          p,
                          style: const TextStyle(color: Colors.white, height: 1.25),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.favorite_border, color: Colors.white70, size: 18),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, color: Colors.white70, size: 18),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _PrimaryButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFFFD700).withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFFFD700).withValues(alpha: 0.45)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: const Color(0xFFFFD700), size: 18),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFFFFD700),
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/* =======================
   STAT BOX
======================= */
class _StatBox extends StatelessWidget {
  final String title;
  final String value;

  const _StatBox({required this.title, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Glass(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFFFD700),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  title,
                  style: const TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/* =======================
   COMMENT MODEL (Local Demo)
======================= */
class _PostCommentCodec {
  static const List<String> demoUsers = [
    'murad.lamido',
    'emma.w',
    'alex.j',
    'sarah.c',
    'lamido.team',
    'mido.heart',
  ];

  static String newId() => DateTime.now().microsecondsSinceEpoch.toString();

  /// migrate old `List<String>` => `List<Map>`
  static List<Map<String, dynamic>> migrate(List<dynamic> raw) {
    final out = <Map<String, dynamic>>[];
    for (final item in raw) {
      if (item is String) {
        out.add({
          'id': newId(),
          'text': item,
          'user': 'murad.lamido',
          'ts': DateTime.now().millisecondsSinceEpoch,
          'parentId': null,
          'reactions': <String, int>{'❤️': 0, '😂': 0, '🔥': 0, '👏': 0, '😮': 0},
          'myReaction': null,
          'deleted': false,
        });
      } else if (item is Map) {
        out.add(Map<String, dynamic>.from(item));
      }
    }
    for (final c in out) {
      c['id'] ??= newId();
      c['text'] ??= '';
      c['user'] ??= 'murad.lamido';
      c['ts'] ??= DateTime.now().millisecondsSinceEpoch;
      c['parentId'] = c['parentId'];
      c['reactions'] ??= <String, int>{'❤️': 0, '😂': 0, '🔥': 0, '👏': 0, '😮': 0};
      c['myReaction'] = c['myReaction'];
      c['deleted'] ??= false;
    }
    return out;
  }
}

/* =======================
   POST COMMENTS SHEET
======================= */
class _PostCommentsSheet extends StatefulWidget {
  final String title;
  final String subtitle;
  final List<Map<String, dynamic>> initialComments;
  final ValueChanged<List<Map<String, dynamic>>> onChange;

  final String highlightQuery;

  const _PostCommentsSheet({
    required this.title,
    required this.subtitle,
    required this.initialComments,
    required this.onChange,
    required this.highlightQuery,
  });

  @override
  State<_PostCommentsSheet> createState() => _PostCommentsSheetState();
}

class _PostCommentsSheetState extends State<_PostCommentsSheet> {
  late final List<Map<String, dynamic>> _items;
  final TextEditingController _ctrl = TextEditingController();

  final List<String> _users = _PostCommentCodec.demoUsers;
  bool _showMentions = false;
  String _mentionQuery = '';
  List<String> _mentionResults = const [];

  String? _replyToId;
  String? _replyToUser;

  final Map<String, bool> _collapsed = {};

  @override
  void initState() {
    super.initState();
    _items = List<Map<String, dynamic>>.from(widget.initialComments);

    _ctrl.addListener(() {
      final q = _currentMentionQuery(_ctrl.text, _ctrl.selection.baseOffset);
      if (q == null) {
        if (_showMentions) setState(() => _showMentions = false);
        return;
      }

      final query = q.toLowerCase();
      final results = _users.where((u) => u.toLowerCase().contains(query)).take(6).toList(growable: false);

      setState(() {
        _showMentions = true;
        _mentionQuery = q;
        _mentionResults = results;
      });
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _notifyChange() {
    widget.onChange(List<Map<String, dynamic>>.from(_items));
  }

  void _startReply(Map<String, dynamic> comment) {
    setState(() {
      _replyToId = comment['id'] as String?;
      _replyToUser = (comment['user'] as String?) ?? 'user';
    });
    FocusScope.of(context).requestFocus(FocusNode());
  }

  void _cancelReply() {
    setState(() {
      _replyToId = null;
      _replyToUser = null;
    });
  }

  void _send() {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;

    final newItem = <String, dynamic>{
      'id': _PostCommentCodec.newId(),
      'text': text,
      'user': 'murad.lamido',
      'ts': DateTime.now().millisecondsSinceEpoch,
      'parentId': _replyToId,
      'reactions': <String, int>{'❤️': 0, '😂': 0, '🔥': 0, '👏': 0, '😮': 0},
      'myReaction': null,
      'deleted': false,
    };

    setState(() {
      _items.add(newItem);
      _ctrl.clear();
      _showMentions = false;
      _mentionQuery = '';
      _mentionResults = const [];
      _replyToId = null;
      _replyToUser = null;
    });

    _notifyChange();
  }

  void _toggleReaction(Map<String, dynamic> comment, String emoji) {
    if ((comment['deleted'] as bool?) == true) return;

    final prev = comment['myReaction'] as String?;
    final reactions = Map<String, int>.from((comment['reactions'] as Map?) ?? {});

    setState(() {
      if (prev != null) {
        final pv = reactions[prev] ?? 0;
        reactions[prev] = (pv - 1).clamp(0, 999999);
      }
      if (prev == emoji) {
        comment['myReaction'] = null;
      } else {
        comment['myReaction'] = emoji;
        final cur = reactions[emoji] ?? 0;
        reactions[emoji] = (cur + 1).clamp(0, 999999);
      }
      comment['reactions'] = reactions;
    });

    _notifyChange();
  }

  void _insertAtCursor(String insert) {
    final value = _ctrl.value;
    final start = value.selection.start;
    final end = value.selection.end;
    final newText = value.text.replaceRange(start, end, insert);
    final newPos = start + insert.length;
    _ctrl.value = value.copyWith(
      text: newText,
      selection: TextSelection.collapsed(offset: newPos),
      composing: TextRange.empty,
    );
  }

  String? _currentMentionQuery(String text, int cursor) {
    if (cursor < 0 || cursor > text.length) return null;
    final left = text.substring(0, cursor);

    final lastSpace = left.lastIndexOf(RegExp(r'[\s\n\t]'));
    final tokenStart = lastSpace == -1 ? 0 : lastSpace + 1;

    final token = left.substring(tokenStart);
    if (!token.startsWith('@')) return null;
    if (token.length == 1) return '';

    final afterAt = token.substring(1);
    if (!RegExp(r'^[A-Za-z0-9._-]*$').hasMatch(afterAt)) return null;
    return afterAt;
  }

  void _replaceCurrentMentionWith(String username) {
    final value = _ctrl.value;
    final cursor = value.selection.baseOffset;
    final text = value.text;

    final left = text.substring(0, cursor);
    final right = text.substring(cursor);

    final lastSpace = left.lastIndexOf(RegExp(r'[\s\n\t]'));
    final tokenStart = lastSpace == -1 ? 0 : lastSpace + 1;

    final token = left.substring(tokenStart);
    if (!token.startsWith('@')) return;

    final newLeft = '${left.substring(0, tokenStart)}@$username ';
    final newText = newLeft + right;

    _ctrl.value = value.copyWith(
      text: newText,
      selection: TextSelection.collapsed(offset: newLeft.length),
      composing: TextRange.empty,
    );

    setState(() {
      _showMentions = false;
      _mentionQuery = '';
      _mentionResults = const [];
    });
  }

  Map<String?, List<Map<String, dynamic>>> _buildTree() {
    final map = <String?, List<Map<String, dynamic>>>{};
    for (final c in _items) {
      final pid = c['parentId'] as String?;
      (map[pid] ??= <Map<String, dynamic>>[]).add(c);
    }
    for (final k in map.keys) {
      map[k]!.sort((a, b) => (a['ts'] as int).compareTo(b['ts'] as int));
    }
    return map;
  }

  int _directChildCount(Map<String?, List<Map<String, dynamic>>> tree, String id) {
    return (tree[id] ?? const []).length;
  }

  int _totalDescendants(Map<String?, List<Map<String, dynamic>>> tree, String id) {
    int count = 0;
    final kids = tree[id] ?? const [];
    count += kids.length;
    for (final k in kids) {
      final kidId = k['id'] as String?;
      if (kidId != null) {
        count += _totalDescendants(tree, kidId);
      }
    }
    return count;
  }

  void _toggleCollapse(String id) {
    setState(() {
      _collapsed[id] = !(_collapsed[id] ?? false);
    });
  }

  Future<void> _editComment(Map<String, dynamic> comment) async {
    if ((comment['deleted'] as bool?) == true) return;

    final initial = (comment['text'] as String?) ?? '';
    final ctrl = TextEditingController(text: initial);

    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final bottom = MediaQuery.of(ctx).viewInsets.bottom;
        return Padding(
          padding: EdgeInsets.only(bottom: bottom),
          child: Glass(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Edit comment',
                    style: TextStyle(color: Color(0xFFFFD700), fontWeight: FontWeight.w900, fontSize: 16),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: ctrl,
                    maxLines: null,
                    decoration: InputDecoration(
                      hintText: 'Update your comment...',
                      hintStyle: const TextStyle(color: Colors.white70),
                      filled: true,
                      fillColor: Colors.white.withValues(alpha: 0.06),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: const BorderSide(color: Color(0xFFFFD700), width: 1.2),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    style: const TextStyle(color: Colors.white),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _MiniButton(
                          label: 'Cancel',
                          icon: Icons.close,
                          tone: _MiniTone.neutral,
                          onTap: () => Navigator.of(ctx).pop(null),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _MiniButton(
                          label: 'Save',
                          icon: Icons.check,
                          tone: _MiniTone.gold,
                          onTap: () => Navigator.of(ctx).pop(ctrl.text.trim()),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (result == null) return;
    if (result.isEmpty) return;

    setState(() {
      comment['text'] = result;
      comment['edited'] = true;
    });
    _notifyChange();
  }

  void _deleteCommentAndChildren(String id) {
    final toRemove = <String>{id};

    bool added = true;
    while (added) {
      added = false;
      for (final c in _items) {
        final cid = c['id'] as String?;
        final pid = c['parentId'] as String?;
        if (cid == null) continue;
        if (pid != null && toRemove.contains(pid) && !toRemove.contains(cid)) {
          toRemove.add(cid);
          added = true;
        }
      }
    }

    setState(() {
      _items.removeWhere((c) => toRemove.contains(c['id']));
      _collapsed.removeWhere((key, _) => toRemove.contains(key));
      if (_replyToId != null && toRemove.contains(_replyToId)) {
        _replyToId = null;
        _replyToUser = null;
      }
    });

    _notifyChange();
  }

  Future<void> _confirmDelete(Map<String, dynamic> comment) async {
    final id = comment['id'] as String?;
    if (id == null) return;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: const Color(0xFF0B0F2A),
          title: const Text('Delete comment?', style: TextStyle(color: Colors.white)),
          content: const Text(
            'This will delete the comment and all replies under it.',
            style: TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel', style: TextStyle(color: Colors.white70)),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Delete', style: TextStyle(color: Color(0xFFFFD700), fontWeight: FontWeight.w900)),
            ),
          ],
        );
      },
    );

    if (ok == true) {
      _deleteCommentAndChildren(id);
    }
  }

  List<Widget> _renderBranch({
    required Map<String?, List<Map<String, dynamic>>> tree,
    required String? parentId,
    required int depth,
  }) {
    final children = tree[parentId] ?? const [];
    if (children.isEmpty) return const [];

    final widgets = <Widget>[];
    for (final c in children) {
      final d = depth.clamp(0, 6);
      final indent = 18.0 * d;

      final id = c['id'] as String? ?? '';
      final childCount = id.isEmpty ? 0 : _directChildCount(tree, id);
      final totalKids = id.isEmpty ? 0 : _totalDescendants(tree, id);
      final isCollapsed = id.isEmpty ? false : (_collapsed[id] ?? false);

      widgets.add(
        Padding(
          padding: EdgeInsets.only(left: indent),
          child: _CommentTile(
            comment: c,
            isReply: depth > 0,
            childCount: childCount,
            totalDescendants: totalKids,
            collapsed: isCollapsed,
            onToggleCollapse: childCount == 0 || id.isEmpty ? null : () => _toggleCollapse(id),
            onReply: () => _startReply(c),
            onReact: (e) => _toggleReaction(c, e),
            onEdit: () => _editComment(c),
            onDelete: () => _confirmDelete(c),
            highlightQuery: widget.highlightQuery,
          ),
        ),
      );

      widgets.add(const SizedBox(height: 8));

      if (!isCollapsed && id.isNotEmpty) {
        widgets.addAll(
          _renderBranch(
            tree: tree,
            parentId: id,
            depth: depth + 1,
          ),
        );
        widgets.add(const SizedBox(height: 4));
      }
    }

    return widgets;
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets.bottom;
    final tree = _buildTree();

    return Container(
      decoration: const BoxDecoration(color: Colors.transparent),
      child: DraggableScrollableSheet(
        initialChildSize: 0.66,
        minChildSize: 0.32,
        maxChildSize: 0.92,
        builder: (ctx, scrollCtrl) {
          return ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                padding: EdgeInsets.only(bottom: viewInsets),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
                ),
                child: Stack(
                  children: [
                    Column(
                      children: [
                        const SizedBox(height: 10),
                        Container(
                          width: 42,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  widget.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w900),
                                ),
                              ),
                              IconButton(
                                onPressed: () => Navigator.of(context).pop(),
                                icon: const Icon(Icons.close, color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                          child: _HighlightText(
                            text: widget.subtitle,
                            query: widget.highlightQuery,
                            style: const TextStyle(color: Colors.white70, height: 1.2),
                            highlightStyle: const TextStyle(
                              color: Color(0xFFFFD700),
                              fontWeight: FontWeight.w900,
                              backgroundColor: Color(0x33FFD700),
                            ),
                            maxLines: 2,
                          ),
                        ),
                        if (_replyToId != null)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                            child: Glass(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                child: Row(
                                  children: [
                                    const Icon(Icons.reply, color: Color(0xFFFFD700), size: 18),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        'Replying to @${_replyToUser ?? "user"}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(color: Color(0xFFFFD700), fontWeight: FontWeight.w900),
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: _cancelReply,
                                      icon: const Icon(Icons.close, color: Colors.white),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        Expanded(
                          child: ListView(
                            controller: scrollCtrl,
                            padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                            children: [
                              ..._renderBranch(tree: tree, parentId: null, depth: 0),
                              if (_items.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 40),
                                  child: Center(
                                    child: Text(
                                      'لا يوجد تعليقات بعد… كن أول من يعلق ✨',
                                      style: TextStyle(
                                        color: Colors.white.withValues(alpha: 0.7),
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _ctrl,
                                  textInputAction: TextInputAction.send,
                                  onSubmitted: (_) => _send(),
                                  decoration: InputDecoration(
                                    hintText: "اكتب تعليقًا... (اكتب @ لذكر حساب)",
                                    hintStyle: const TextStyle(color: Colors.white70),
                                    filled: true,
                                    fillColor: Colors.white.withValues(alpha: 0.06),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(16),
                                      borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(16),
                                      borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(16),
                                      borderSide: const BorderSide(color: Color(0xFFFFD700), width: 1.2),
                                    ),
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  ),
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton(
                                tooltip: 'Mention',
                                onPressed: () => _insertAtCursor('@'),
                                icon: const Icon(Icons.alternate_email, color: Colors.white),
                              ),
                              IconButton(
                                onPressed: _send,
                                icon: const Icon(Icons.send, color: Color(0xFFFFD700)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (_showMentions)
                      Positioned(
                        left: 12,
                        right: 12,
                        bottom: 72 + viewInsets,
                        child: _MentionsDropdown(
                          title: _mentionQuery.isEmpty ? 'Mention someone' : 'Results for "@$_mentionQuery"',
                          users: _mentionResults.isEmpty ? _users.take(6).toList() : _mentionResults,
                          onPick: (u) => _replaceCurrentMentionWith(u),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/* =======================
   Comment Tile UI
======================= */
class _CommentTile extends StatelessWidget {
  final Map<String, dynamic> comment;
  final bool isReply;

  final int childCount;
  final int totalDescendants;
  final bool collapsed;
  final VoidCallback? onToggleCollapse;

  final VoidCallback onReply;
  final ValueChanged<String> onReact;

  final VoidCallback onEdit;
  final VoidCallback onDelete;

  final String highlightQuery;

  const _CommentTile({
    required this.comment,
    required this.onReply,
    required this.onReact,
    required this.onEdit,
    required this.onDelete,
    required this.highlightQuery,
    this.isReply = false,
    this.childCount = 0,
    this.totalDescendants = 0,
    this.collapsed = false,
    this.onToggleCollapse,
  });

  @override
  Widget build(BuildContext context) {
    final user = (comment['user'] as String?) ?? 'user';
    final text = (comment['text'] as String?) ?? '';
    final my = comment['myReaction'] as String?;
    final reactions = Map<String, int>.from((comment['reactions'] as Map?) ?? {});
    final deleted = (comment['deleted'] as bool?) == true;
    final edited = (comment['edited'] as bool?) == true;

    final emojis = const ['❤️', '😂', '🔥', '👏', '😮'];
    for (final e in emojis) {
      reactions[e] = reactions[e] ?? 0;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 14,
                backgroundColor: const Color(0xFF1E5BFF),
                child: Text(
                  user.isNotEmpty ? user.characters.first.toUpperCase() : 'U',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _HighlightText(
                  text: '@$user',
                  query: highlightQuery,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
                  highlightStyle: const TextStyle(
                    color: Color(0xFFFFD700),
                    fontWeight: FontWeight.w900,
                    backgroundColor: Color(0x33FFD700),
                  ),
                  maxLines: 1,
                ),
              ),
              Text(
                isReply ? 'Reply' : 'Comment',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.55), fontWeight: FontWeight.w700, fontSize: 12),
              ),
              const SizedBox(width: 6),
              PopupMenuButton<String>(
                tooltip: 'More',
                color: const Color(0xFF0B0F2A),
                icon: const Icon(Icons.more_horiz, color: Colors.white70, size: 20),
                onSelected: (v) {
                  if (v == 'edit') onEdit();
                  if (v == 'delete') onDelete();
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'edit',
                    enabled: !deleted,
                    child: Row(
                      children: const [
                        Icon(Icons.edit, size: 18, color: Colors.white70),
                        SizedBox(width: 8),
                        Text('Edit', style: TextStyle(color: Colors.white)),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: const [
                        Icon(Icons.delete_outline, size: 18, color: Color(0xFFFFD700)),
                        SizedBox(width: 8),
                        Text('Delete', style: TextStyle(color: Color(0xFFFFD700), fontWeight: FontWeight.w900)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (deleted)
            Text(
              'This comment was deleted.',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.55), fontStyle: FontStyle.italic),
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _HighlightText(
                    text: text,
                    query: highlightQuery,
                    style: const TextStyle(color: Colors.white, height: 1.25),
                    highlightStyle: const TextStyle(
                      color: Color(0xFFFFD700),
                      fontWeight: FontWeight.w900,
                      backgroundColor: Color(0x33FFD700),
                    ),
                  ),
                ),
                if (edited)
                  Padding(
                    padding: const EdgeInsets.only(left: 8, top: 2),
                    child: Text(
                      'edited',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.45),
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                      ),
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 10),
          if (childCount > 0 && onToggleCollapse != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: onToggleCollapse,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        collapsed ? Icons.keyboard_arrow_down : Icons.keyboard_arrow_up,
                        size: 18,
                        color: const Color(0xFFFFD700),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        collapsed ? 'Show replies ($totalDescendants)' : 'Hide replies ($totalDescendants)',
                        style: const TextStyle(
                          color: Color(0xFFFFD700),
                          fontWeight: FontWeight.w900,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final e in emojis)
                InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: deleted ? null : () => onReact(e),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: (my == e)
                          ? const Color(0xFFFFD700).withValues(alpha: 0.18)
                          : Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: (my == e)
                            ? const Color(0xFFFFD700).withValues(alpha: 0.55)
                            : Colors.white.withValues(alpha: 0.14),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(e, style: const TextStyle(fontSize: 13)),
                        const SizedBox(width: 6),
                        Text(
                          '${reactions[e] ?? 0}',
                          style: TextStyle(
                            color: (my == e) ? const Color(0xFFFFD700) : Colors.white70,
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: deleted ? null : onReply,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Icon(Icons.reply, size: 16, color: Colors.white),
                      SizedBox(width: 6),
                      Text('Reply', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/* =======================
   Small button used in edit sheet
======================= */
enum _MiniTone { neutral, gold }

class _MiniButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final _MiniTone tone;
  final VoidCallback onTap;

  const _MiniButton({
    required this.label,
    required this.icon,
    required this.tone,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isGold = tone == _MiniTone.gold;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
        decoration: BoxDecoration(
          color: (isGold ? const Color(0xFFFFD700) : Colors.white).withValues(alpha: isGold ? 0.14 : 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: (isGold ? const Color(0xFFFFD700) : Colors.white).withValues(alpha: isGold ? 0.45 : 0.18),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: isGold ? const Color(0xFFFFD700) : Colors.white70, size: 18),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: isGold ? const Color(0xFFFFD700) : Colors.white70,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/* =======================
   Mentions Dropdown UI
======================= */
class _MentionsDropdown extends StatelessWidget {
  final String title;
  final List<String> users;
  final ValueChanged<String> onPick;

  const _MentionsDropdown({
    required this.title,
    required this.users,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    return Glass(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Icon(Icons.alternate_email, color: Color(0xFFFFD700), size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      color: Color(0xFFFFD700),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...users.map(
              (u) => InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => onPick(u),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  child: Row(
                    children: [
                      const CircleAvatar(
                        radius: 14,
                        backgroundColor: Color(0xFF1E5BFF),
                        child: Icon(Icons.person, color: Colors.white, size: 16),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '@$u',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                        ),
                      ),
                      const Icon(Icons.add, color: Colors.white70, size: 18),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
