import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/local_storage_service.dart';
import 'sudoku_screen.dart';
import 'nonogram_screen.dart';
import 'queens_screen.dart';
import 'zip_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _selectedCategory = 'Logic';
  final List<String> _categories = ['★ Favorites', 'Logic', 'Path', 'Shape'];
  Set<String> _favorites = {};

  final List< Map<String, dynamic> > _puzzles = [
    {'name': 'Sudoku', 'category': 'Logic', 'icon': Icons.grid_on, 'playable': true},
    {'name': 'Nonogram', 'category': 'Logic', 'icon': Icons.grid_4x4, 'playable': true},
    {'name': 'Queens', 'category': 'Logic', 'icon': Icons.workspace_premium, 'playable': true},
    {'name': 'Zip', 'category': 'Path', 'icon': Icons.timeline, 'playable': true},
    {'name': 'Flow Connect', 'category': 'Path', 'icon': Icons.hub, 'playable': false},
    {'name': 'Water Sort', 'category': 'Shape', 'icon': Icons.water_drop, 'playable': false},
    {'name': 'Patches', 'category': 'Shape', 'icon': Icons.dashboard, 'playable': false},
  ];

  @override
  void initState() {
    super.initState();
    _loadFavorites();
  }

  Future<void> _loadFavorites() async {
    final favs = await LocalStorageService.getFavorites();
    if (mounted) {
      setState(() => _favorites = favs.toSet());
    }
  }

  Future<void> _toggleFavorite(String name) async {
    setState(() {
      if (_favorites.contains(name)) {
        _favorites.remove(name);
      } else {
        _favorites.add(name);
      }
    });
    await LocalStorageService.setFavorites(_favorites.toList());
  }

  String _formatTime(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _showQuickSettings() async {
    bool haptics = await LocalStorageService.getHapticsEnabled();
    bool autoX = await LocalStorageService.getNonogramAutoX();
    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Game Settings', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const Divider(),
                SwitchListTile(
                  secondary: const Icon(Icons.vibration, color: Colors.deepPurpleAccent),
                  title: const Text('Vibration (Haptic Feedback)'),
                  subtitle: const Text('Vibrate on moves and completions'),
                  value: haptics,
                  onChanged: (val) async {
                    setSheetState(() => haptics = val);
                    await LocalStorageService.setHapticsEnabled(val);
                  },
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.auto_fix_high, color: Colors.greenAccent),
                  title: const Text('Nonogram Auto-X'),
                  subtitle: const Text('Auto-fill X when a row or column is solved'),
                  value: autoX,
                  onChanged: (val) async {
                    setSheetState(() => autoX = val);
                    await LocalStorageService.setNonogramAutoX(val);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openPuzzleSheet(String name) async {
    if (name != 'Sudoku' && name != 'Nonogram' && name != 'Queens' && name != 'Zip') {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$name is coming soon!')),
      );
      return;
    }

    final gameKey = name.toLowerCase();
    final savedGame = await LocalStorageService.loadGame(gameKey);
    if (!mounted) return;

    final List< Map<String, String> > difficulties = name == 'Sudoku'
        ? [
            {'key': 'Easy', 'label': 'Easy', 'sub': '50 Base RP'},
            {'key': 'Medium', 'label': 'Medium', 'sub': '100 Base RP'},
            {'key': 'Hard', 'label': 'Hard', 'sub': '150 Base RP'},
            {'key': 'Expert', 'label': 'Expert', 'sub': '220 Base RP'},
          ]
        : name == 'Nonogram'
            ? [
                {'key': 'Easy', 'label': 'Easy (5x5)', 'sub': '50 Base RP'},
                {'key': 'Medium', 'label': 'Medium (7x7)', 'sub': '100 Base RP'},
                {'key': 'Hard', 'label': 'Hard (10x10)', 'sub': '150 Base RP'},
              ]
            : name == 'Queens'
            ? [
                {'key': 'Easy', 'label': 'Easy (6x6)', 'sub': '50 Base RP'},
                {'key': 'Medium', 'label': 'Medium (7x7)', 'sub': '100 Base RP'},
                {'key': 'Hard', 'label': 'Hard (8x8)', 'sub': '150 Base RP'},
              ]
            : [
                {'key': 'Easy', 'label': 'Easy (5x5)', 'sub': '50 Base RP'},
                {'key': 'Medium', 'label': 'Medium (6x6)', 'sub': '100 Base RP'},
                {'key': 'Hard', 'label': 'Hard (7x7)', 'sub': '150 Base RP'},
              ];

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                name,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),

              // CONTINUE BUTTON IF A SAVED GAME EXISTS
              if (savedGame != null) ...[
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    backgroundColor: Colors.deepPurpleAccent,
                  ),
                  icon: const Icon(Icons.play_arrow),
                  label: Text(
                    'Continue (${savedGame['difficulty'] ?? 'Saved'} • ${_formatTime((savedGame['elapsedSeconds'] as int?) ?? 0)})',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => name == 'Sudoku'
                            ? const SudokuScreen(resumeSaved: true)
                            : name == 'Nonogram'
                                ? const NonogramScreen(resumeSaved: true)
                                : name == 'Queens' 
                                  ? const QueensScreen(resumeSaved: true) 
                                  : const ZipScreen(resumeSaved: true)
                      ),
                    );
                  },
                ),
                const SizedBox(height: 16),
                const Text(
                  'Or Start New Game',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey, fontSize: 13),
                ),
                const SizedBox(height: 10),
              ],

              // DIFFICULTY BUTTONS
              ...difficulties.map((d) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => name == 'Sudoku'
                              ? SudokuScreen(difficulty: d['key']!, resumeSaved: false)
                              : name == 'Nonogram'
                                  ? NonogramScreen(difficulty: d['key']!, resumeSaved: false)
                                  : name == 'Queens' 
                                    ? QueensScreen(difficulty: d['key']!, resumeSaved: false) 
                                    : ZipScreen(difficulty: d['key']!, resumeSaved: false)
                        ),
                      );
                    },
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          d['label']!,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                        ),
                        Text(
                          d['sub']!,
                          style: const TextStyle(fontSize: 12, color: Colors.amberAccent),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPuzzleList(Map<String, dynamic> resolvePoints) {
    final filteredPuzzles = _puzzles.where((p) {
      if (_selectedCategory == '★ Favorites') {
        return _favorites.contains(p['name']);
      }
      return p['category'] == _selectedCategory;
    }).toList();

    if (filteredPuzzles.isEmpty) {
      return const Center(
        child: Text(
          'No favorite puzzles yet.\nTap the star icon on any puzzle to add it here!',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey),
        ),
      );
    }

    return ListView.separated(
      itemCount: filteredPuzzles.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final puzzle = filteredPuzzles[index];
        final String name = puzzle['name'] as String;
        final IconData icon = puzzle['icon'] as IconData;
        final bool isFav = _favorites.contains(name);
        final bool isPlayable = puzzle['playable'] as bool;
        final int rp = (resolvePoints[name] ?? 0) as int;

        return Card(
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: InkWell(
            onTap: () => _openPuzzleSheet(name),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: Colors.deepPurpleAccent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, size: 24, color: Colors.deepPurpleAccent),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isPlayable ? '$rp RP' : 'Coming Soon',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isPlayable ? Colors.amberAccent : Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      isFav ? Icons.star : Icons.star_border,
                      color: isFav ? Colors.amber : Colors.grey,
                      size: 22,
                    ),
                    onPressed: () => _toggleFavorite(name),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Puzzle ReSolve', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: 'Game Settings',
            onPressed: _showQuickSettings,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // DAILY 3 PUZZLES CARD
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF4A148C), Color(0xFF7B1FA2)],
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Daily 3 Puzzles', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                      Icon(Icons.local_fire_department, color: Colors.orangeAccent),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text('Complete today\'s 3 puzzles to keep your streak alive.', style: TextStyle(color: Colors.white70)),
                  const SizedBox(height: 12),
                  Row(
                    children: ['Sudoku', 'Zip', 'Nonogram'].map((name) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Chip(
                          label: Text(name, style: const TextStyle(fontSize: 12)),
                          visualDensity: VisualDensity.compact,
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // CATEGORY FILTERS
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _categories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final cat = _categories[index];
                  return ChoiceChip(
                    label: Text(cat),
                    selected: _selectedCategory == cat,
                    onSelected: (_) => setState(() => _selectedCategory = cat),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),

            // COMPACT PUZZLE CARDS WITH LIVE FIRESTORE RP
            Expanded(
              child: StreamBuilder<User?>(
                stream: FirebaseAuth.instance.authStateChanges(),
                builder: (context, authSnap) {
                  final user = authSnap.data;
                  if (user == null) {
                    return _buildPuzzleList({});
                  }
                  return StreamBuilder<DocumentSnapshot>(
                    stream: FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots(),
                    builder: (context, docSnap) {
                      final data = docSnap.data?.data() as Map<String, dynamic>? ?? {};
                      final rpMap = Map<String, dynamic>.from(data['resolvePoints'] ?? {});
                      return _buildPuzzleList(rpMap);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}