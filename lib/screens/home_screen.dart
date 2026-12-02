import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'sudoku_screen.dart';
import 'nonogram_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _selectedCategory = 'Logic';
  final List<String> _categories = ['★ Favorites', 'Logic', 'Path', 'Shape'];
  final List<String> _difficulties = ['Easy', 'Medium', 'Hard'];

  final List< Map<String, dynamic> > _puzzles = [
    {'name': 'Sudoku', 'category': 'Logic', 'icon': Icons.grid_on, 'fav': true, 'playable': true},
    {'name': 'Nonogram', 'category': 'Logic', 'icon': Icons.grid_4x4, 'fav': true, 'playable': true},
    {'name': 'Queens', 'category': 'Logic', 'icon': Icons.workspace_premium, 'fav': false, 'playable': false},
    {'name': 'Zip', 'category': 'Path', 'icon': Icons.timeline, 'fav': false, 'playable': false},
    {'name': 'Flow Connect', 'category': 'Path', 'icon': Icons.hub, 'fav': false, 'playable': false},
    {'name': 'Water Sort', 'category': 'Shape', 'icon': Icons.water_drop, 'fav': false, 'playable': false},
    {'name': 'Patches', 'category': 'Shape', 'icon': Icons.dashboard, 'fav': false, 'playable': false},
  ];

  // Stores the selected difficulty per puzzle
  final Map<String, String> _selectedDifficulties = {
    'Sudoku': 'Medium',
    'Nonogram': 'Easy',
  };

  void _openPuzzle(String name) {
    final difficulty = _selectedDifficulties[name] ?? 'Medium';
    if (name == 'Sudoku') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => SudokuScreen(difficulty: difficulty)),
      );
    } else if (name == 'Nonogram') {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => NonogramScreen(difficulty: difficulty)),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$name is coming soon!')),
      );
    }
  }

  Widget _buildPuzzleList(Map<String, dynamic> resolvePoints) {
    final filteredPuzzles = _puzzles.where((p) {
      if (_selectedCategory == '★ Favorites') return p['fav'] == true;
      return p['category'] == _selectedCategory;
    }).toList();

    return ListView.separated(
      itemCount: filteredPuzzles.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final puzzle = filteredPuzzles[index];
        final String name = puzzle['name'] as String;
        final IconData icon = puzzle['icon'] as IconData;
        final bool isFav = puzzle['fav'] as bool;
        final bool isPlayable = puzzle['playable'] as bool;
        final int rp = (resolvePoints[name] ?? 0) as int;
        final String currentDiff = _selectedDifficulties[name] ?? 'Medium';

        return Card(
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: InkWell(
            onTap: () => _openPuzzle(name),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // TOP ROW: Icon + Name + RP + Favorite Star
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.deepPurpleAccent.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(icon, size: 28, color: Colors.deepPurpleAccent),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isPlayable ? '$rp RP' : 'Coming Soon',
                              style: TextStyle(
                                fontSize: 13,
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
                        ),
                        onPressed: () {
                          setState(() => puzzle['fav'] = !isFav);
                        },
                      ),
                    ],
                  ),

                  // BOTTOM ROW: Difficulty Switch (for playable puzzles)
                  if (isPlayable) ...[
                    const SizedBox(height: 14),
                    Row(
                      children: _difficulties.map((diff) {
                        final isSelected = currentDiff == diff;
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: GestureDetector(
                              onTap: () {
                                setState(() => _selectedDifficulties[name] = diff);
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 150),
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? Colors.deepPurpleAccent
                                      : Colors.white.withValues(alpha: 0.06),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: isSelected
                                        ? Colors.purpleAccent
                                        : Colors.white12,
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    diff,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                      color: isSelected ? Colors.white : Colors.white70,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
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
            const SizedBox(height: 20),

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
            const SizedBox(height: 16),

            // HORIZONTAL PUZZLE CARDS WITH LIVE FIRESTORE RP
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