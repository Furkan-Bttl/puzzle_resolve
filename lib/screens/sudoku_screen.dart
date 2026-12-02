import 'dart:math';
import 'package:flutter/material.dart';
import '../services/score_service.dart';

class SudokuScreen extends StatefulWidget {
  const SudokuScreen({super.key});

  @override
  State<SudokuScreen> createState() => _SudokuScreenState();
}

class _SudokuScreenState extends State<SudokuScreen> {
  final _scoreService = ScoreService();

  late List< List<int> > _board;
  late List< List<bool> > _isFixed;
  late List< List< Set<int> > > _notes;

  int? _selectedRow;
  int? _selectedCol;
  bool _isNotesMode = false;
  bool _highlightSameNumbers = true;
  bool _isCompleted = false;

  @override
  void initState() {
    super.initState();
    _generateNewGame();
  }

  void _generateNewGame() {
    final rand = Random();

    List< List<int> > grid = [
      [5, 3, 4, 6, 7, 8, 9, 1, 2],
      [6, 7, 2, 1, 9, 5, 3, 4, 8],
      [1, 9, 8, 3, 4, 2, 5, 6, 7],
      [8, 5, 9, 7, 6, 1, 4, 2, 3],
      [4, 2, 6, 8, 5, 3, 7, 9, 1],
      [7, 1, 3, 9, 2, 4, 8, 5, 6],
      [9, 6, 1, 5, 3, 7, 2, 8, 4],
      [2, 8, 7, 4, 1, 9, 6, 3, 5],
      [3, 4, 5, 2, 8, 6, 1, 7, 9],
    ];

    // Shuffle digits 1-9
    final digits = [1, 2, 3, 4, 5, 6, 7, 8, 9]..shuffle(rand);
    for (int r = 0; r < 9; r++) {
      for (int c = 0; c < 9; c++) {
        grid[r][c] = digits[grid[r][c] - 1];
      }
    }

    // Shuffle rows within each 3-row band
    for (int band = 0; band < 3; band++) {
      final rows = [0, 1, 2]..shuffle(rand);
      final bandCopy = [
        List<int>.from(grid[band * 3]),
        List<int>.from(grid[band * 3 + 1]),
        List<int>.from(grid[band * 3 + 2]),
      ];
      for (int i = 0; i < 3; i++) {
        grid[band * 3 + i] = bandCopy[rows[i]];
      }
    }

    _board = List.generate(9, (r) => List<int>.from(grid[r]));
    _isFixed = List.generate(9, (_) => List.filled(9, true));
    _notes = List.generate(9, (_) => List.generate(9, (_) => <int>{}));

    // Remove 36 cells
    int removed = 0;
    while (removed < 36) {
      int r = rand.nextInt(9);
      int c = rand.nextInt(9);
      if (_board[r][c] != 0) {
        _board[r][c] = 0;
        _isFixed[r][c] = false;
        removed++;
      }
    }

    setState(() {
      _selectedRow = null;
      _selectedCol = null;
      _isCompleted = false;
    });
  }

  bool _hasConflict(int row, int col) {
    final val = _board[row][col];
    if (val == 0) return false;

    for (int i = 0; i < 9; i++) {
      if (i != col && _board[row][i] == val) return true;
      if (i != row && _board[i][col] == val) return true;
    }

    final boxRow = (row ~/ 3) * 3;
    final boxCol = (col ~/ 3) * 3;
    for (int r = boxRow; r < boxRow + 3; r++) {
      for (int c = boxCol; c < boxCol + 3; c++) {
        if ((r != row || c != col) && _board[r][c] == val) return true;
      }
    }

    return false;
  }

  bool _isDigitCompleted(int digit) {
    int count = 0;
    for (int r = 0; r < 9; r++) {
      for (int c = 0; c < 9; c++) {
        if (_board[r][c] == digit) {
          if (_hasConflict(r, c)) return false;
          count++;
        }
      }
    }
    return count == 9;
  }

  void _clearPeerNotes(int row, int col, int number) {
    for (int i = 0; i < 9; i++) {
      _notes[row][i].remove(number);
      _notes[i][col].remove(number);
    }
    final boxRow = (row ~/ 3) * 3;
    final boxCol = (col ~/ 3) * 3;
    for (int r = boxRow; r < boxRow + 3; r++) {
      for (int c = boxCol; c < boxCol + 3; c++) {
        _notes[r][c].remove(number);
      }
    }
  }

  void _onNumberTap(int number) {
    if (_isCompleted || _selectedRow == null || _selectedCol == null) return;
    final r = _selectedRow!;
    final c = _selectedCol!;
    if (_isFixed[r][c]) return;

    setState(() {
      if (number == 0) {
        // Erase number or notes
        if (_board[r][c] != 0) {
          _board[r][c] = 0;
        } else {
          _notes[r][c].clear();
        }
      } else if (_isNotesMode) {
        // Toggle candidate note
        _board[r][c] = 0;
        if (_notes[r][c].contains(number)) {
          _notes[r][c].remove(number);
        } else {
          _notes[r][c].add(number);
        }
      } else {
        // Place normal number
        _board[r][c] = number;
        _notes[r][c].clear();
        _clearPeerNotes(r, c, number);
      }
    });

    if (!_isNotesMode && number != 0) {
      _checkWin();
    }
  }

  Future<void> _checkWin() async {
    for (int r = 0; r < 9; r++) {
      for (int c = 0; c < 9; c++) {
        if (_board[r][c] == 0 || _hasConflict(r, c)) return;
      }
    }

    setState(() => _isCompleted = true);

    const earnedPoints = 100;
    final saved = await _scoreService.addResolvePoints('Sudoku', earnedPoints);

    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.emoji_events, color: Colors.amber),
            SizedBox(width: 8),
            Text('Puzzle Solved!'),
          ],
        ),
        content: Text(
          saved
              ? 'Awesome job! You earned +$earnedPoints ReSolve Points (RP) for Sudoku.'
              : 'Awesome job! Sign in from the Profile tab to save your +$earnedPoints RP and track your daily streak.',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: const Text('Back to Home'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              _generateNewGame();
            },
            child: const Text('Play Again'),
          ),
        ],
      ),
    );
  }

  Widget _buildNotesGrid(Set<int> cellNotes) {
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Column(
        children: List.generate(3, (rowIdx) {
          return Expanded(
            child: Row(
              children: List.generate(3, (colIdx) {
                final num = rowIdx * 3 + colIdx + 1;
                final hasNote = cellNotes.contains(num);
                return Expanded(
                  child: Center(
                    child: Text(
                      hasNote ? '$num' : '',
                      style: const TextStyle(
                        fontSize: 9,
                        color: Colors.white70,
                        height: 1,
                      ),
                    ),
                  ),
                );
              }),
            ),
          );
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedValue = (_selectedRow != null && _selectedCol != null)
        ? _board[_selectedRow!][_selectedCol!]
        : 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sudoku'),
        actions: [
          IconButton(
            icon: Icon(
              Icons.highlight,
              color: _highlightSameNumbers ? Colors.amber : Colors.grey,
            ),
            tooltip: _highlightSameNumbers
                ? 'Highlight Same Numbers: ON'
                : 'Highlight Same Numbers: OFF',
            onPressed: () =>
                setState(() => _highlightSameNumbers = !_highlightSameNumbers),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'New Game',
            onPressed: _generateNewGame,
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                // 9x9 SUDOKU GRID
                AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.deepPurpleAccent, width: 2),
                    ),
                    child: GridView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 9,
                      ),
                      itemCount: 81,
                      itemBuilder: (context, index) {
                        final r = index ~/ 9;
                        final c = index % 9;
                        final value = _board[r][c];
                        final cellNotes = _notes[r][c];
                        final isSelected = _selectedRow == r && _selectedCol == c;
                        final isSameNumber = _highlightSameNumbers &&
                            selectedValue != 0 &&
                            value == selectedValue;
                        final isHighlighted = _selectedRow == r || _selectedCol == c;
                        final isConflict = _hasConflict(r, c);

                        Color cellColor = Colors.transparent;
                        if (isSelected) {
                          cellColor = Colors.deepPurpleAccent.withValues(alpha: 0.55);
                        } else if (isSameNumber) {
                          cellColor = Colors.amber.withValues(alpha: 0.28);
                        } else if (isHighlighted) {
                          cellColor = Colors.white.withValues(alpha: 0.06);
                        }

                        return GestureDetector(
                          onTap: () => setState(() {
                            _selectedRow = r;
                            _selectedCol = c;
                          }),
                          child: Container(
                            decoration: BoxDecoration(
                              color: cellColor,
                              border: Border(
                                right: BorderSide(
                                  color: (c == 2 || c == 5)
                                      ? Colors.deepPurpleAccent
                                      : Colors.white24,
                                  width: (c == 2 || c == 5) ? 2 : 0.5,
                                ),
                                bottom: BorderSide(
                                  color: (r == 2 || r == 5)
                                      ? Colors.deepPurpleAccent
                                      : Colors.white24,
                                  width: (r == 2 || r == 5) ? 2 : 0.5,
                                ),
                              ),
                            ),
                            child: value != 0
                                ? Center(
                                    child: Text(
                                      '$value',
                                      style: TextStyle(
                                        fontSize: 20,
                                        fontWeight: _isFixed[r][c]
                                            ? FontWeight.bold
                                            : FontWeight.w500,
                                        color: isConflict
                                            ? Colors.redAccent
                                            : _isFixed[r][c]
                                                ? Colors.white
                                                : Colors.amberAccent,
                                      ),
                                    ),
                                  )
                                : (cellNotes.isNotEmpty
                                    ? _buildNotesGrid(cellNotes)
                                    : null),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // NUMBER PAD (1-9 + NOTES + ERASE)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (int n = 1; n <= 9; n++)
                      Builder(
                        builder: (context) {
                          final isDone = _isDigitCompleted(n);
                          return SizedBox(
                            width: 56,
                            height: 48,
                            child: FilledButton.tonal(
                              onPressed: (isDone && !_isNotesMode)
                                  ? null
                                  : () => _onNumberTap(n),
                              style: (isDone && !_isNotesMode)
                                  ? FilledButton.styleFrom(
                                      backgroundColor: Colors.white10,
                                      foregroundColor: Colors.grey,
                                    )
                                  : null,
                              child: Text(
                                '$n',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    SizedBox(
                      width: 112,
                      height: 48,
                      child: _isNotesMode
                          ? FilledButton.icon(
                              onPressed: () =>
                                  setState(() => _isNotesMode = false),
                              icon: const Icon(Icons.edit_note, size: 20),
                              label: const Text('Notes'),
                            )
                          : OutlinedButton.icon(
                              onPressed: () =>
                                  setState(() => _isNotesMode = true),
                              icon: const Icon(Icons.edit_note, size: 20),
                              label: const Text('Notes'),
                            ),
                    ),
                    SizedBox(
                      width: 112,
                      height: 48,
                      child: OutlinedButton.icon(
                        onPressed: () => _onNumberTap(0),
                        icon: const Icon(Icons.backspace_outlined, size: 18),
                        label: const Text('Erase'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}