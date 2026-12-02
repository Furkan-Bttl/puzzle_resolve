import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../services/score_service.dart';

class SudokuScreen extends StatefulWidget {
  final String difficulty;

  const SudokuScreen({super.key, this.difficulty = 'Medium'});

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

  Timer? _timer;
  int _elapsedSeconds = 0;

  int get _cellsToRemove {
    if (widget.difficulty == 'Easy') return 28;
    if (widget.difficulty == 'Hard') return 48;
    return 38;
  }

  int get _basePoints {
    if (widget.difficulty == 'Easy') return 50;
    if (widget.difficulty == 'Hard') return 150;
    return 100;
  }

  int get _targetSeconds {
    if (widget.difficulty == 'Easy') return 120; // 2 min
    if (widget.difficulty == 'Hard') return 420; // 7 min
    return 240; // 4 min
  }

  double _calculateSpeedBonusRate() {
    if (_elapsedSeconds > _targetSeconds) return 0.0;
    final double progress = (_targetSeconds - _elapsedSeconds) / _targetSeconds;
    final double rate = 0.10 + (progress * 0.75);
    return rate.clamp(0.10, 0.75);
  }

  @override
  void initState() {
    super.initState();
    _generateNewGame();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _elapsedSeconds = 0;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !_isCompleted) {
        setState(() => _elapsedSeconds++);
      }
    });
  }

  String _formatTime(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _showInfoDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.info_outline, color: Colors.deepPurpleAccent),
            SizedBox(width: 8),
            Text('Sudoku Guide'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Scoring & Speed Bonus', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text('• Current Difficulty: ${widget.difficulty} (+$_basePoints Base RP)'),
            Text('• Target Time: ${_formatTime(_targetSeconds)}'),
            const Text('• Finish under target time to earn +10% up to +75% Speed Bonus RP.'),
            const Text('• No time penalty if you go over!'),
            const Divider(height: 20),
            const Text('Controls & Helpers', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            const Text('• Highlight Icon (Top): Highlights all matching numbers on the board.'),
            const Text('• Notes Mode: Add small candidate numbers to empty cells.'),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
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

    final digits = [1, 2, 3, 4, 5, 6, 7, 8, 9]..shuffle(rand);
    for (int r = 0; r < 9; r++) {
      for (int c = 0; c < 9; c++) {
        grid[r][c] = digits[grid[r][c] - 1];
      }
    }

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

    int removed = 0;
    while (removed < _cellsToRemove) {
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
    _startTimer();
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
        if (_board[r][c] != 0) {
          _board[r][c] = 0;
        } else {
          _notes[r][c].clear();
        }
      } else if (_isNotesMode) {
        _board[r][c] = 0;
        if (_notes[r][c].contains(number)) {
          _notes[r][c].remove(number);
        } else {
          _notes[r][c].add(number);
        }
      } else {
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

    _timer?.cancel();
    setState(() => _isCompleted = true);

    final double bonusRate = _calculateSpeedBonusRate();
    final int bonusPercent = (bonusRate * 100).round();
    final int speedBonus = (_basePoints * bonusRate).round();
    final int totalPoints = _basePoints + speedBonus;

    final saved = await _scoreService.addResolvePoints('Sudoku', totalPoints);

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
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Difficulty: ${widget.difficulty}'),
            Text('Time: ${_formatTime(_elapsedSeconds)}'),
            const SizedBox(height: 10),
            Text('Base Reward: +$_basePoints RP'),
            if (speedBonus > 0)
              Text(
                'Speed Bonus (+$bonusPercent%): +$speedBonus RP',
                style: const TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold),
              ),
            const Divider(height: 20),
            Text(
              saved
                  ? 'Total Earned: +$totalPoints RP'
                  : 'Sign in from Profile to save your +$totalPoints RP!',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ],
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
        title: Text('Sudoku • ${widget.difficulty}'),
        actions: [
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white10,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.timer_outlined, size: 15, color: Colors.amberAccent),
                  const SizedBox(width: 4),
                  Text(
                    _formatTime(_elapsedSeconds),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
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
            icon: const Icon(Icons.info_outline),
            tooltip: 'How to Play & Scoring',
            onPressed: _showInfoDialog,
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