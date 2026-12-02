import 'sudoku_screen.dart';
import 'nonogram_screen.dart';
import 'package:flutter/material.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _selectedCategory = 'Logic';
  final List<String> _categories = ['★ Favorites', 'Logic', 'Path', 'Shape'];

  final List< Map<String, dynamic> > _puzzles = [
    {'name': 'Sudoku', 'category': 'Logic', 'icon': Icons.grid_on, 'fav': true},
    {'name': 'Nonogram', 'category': 'Logic', 'icon': Icons.grid_4x4, 'fav': true},
    {'name': 'Queens', 'category': 'Logic', 'icon': Icons.workspace_premium, 'fav': false},
    {'name': 'Zip', 'category': 'Path', 'icon': Icons.timeline, 'fav': false},
    {'name': 'Flow Connect', 'category': 'Path', 'icon': Icons.hub, 'fav': false},
    {'name': 'Water Sort', 'category': 'Shape', 'icon': Icons.water_drop, 'fav': false},
    {'name': 'Patches', 'category': 'Shape', 'icon': Icons.dashboard, 'fav': false},
  ];

  @override
  Widget build(BuildContext context) {
    final filteredPuzzles = _puzzles.where((p) {
      if (_selectedCategory == '★ Favorites') return p['fav'] == true;
      return p['category'] == _selectedCategory;
    }).toList();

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

            // PUZZLE CARDS
            Expanded(
              child: GridView.builder(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 200,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 1.1,
                ),
                itemCount: filteredPuzzles.length,
                itemBuilder: (context, index) {
                  final puzzle = filteredPuzzles[index];
                  return Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () {
                      if (puzzle['name'] == 'Sudoku') {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const SudokuScreen()),
                        );
                      } else if (puzzle['name'] == 'Nonogram') {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const NonogramScreen()),
                        );
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('${puzzle['name']} is coming soon!')),
                        );
                      }
                    },
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Icon(puzzle['icon'], size: 32, color: Colors.deepPurpleAccent),
                                IconButton(
                                  icon: Icon(
                                    puzzle['fav'] ? Icons.star : Icons.star_border,
                                    color: puzzle['fav'] ? Colors.amber : Colors.grey,
                                  ),
                                  onPressed: () {
                                    setState(() => puzzle['fav'] = !puzzle['fav']);
                                  },
                                ),
                              ],
                            ),
                            Text(
                              puzzle['name'],
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ),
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