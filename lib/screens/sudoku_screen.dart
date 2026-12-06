import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../services/score_service.dart';
import '../services/local_storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/puzzle_background.dart';

class SudokuScreen extends StatefulWidget {
  final String difficulty;
  final bool resumeSaved;

  const SudokuScreen({
    super.key,
    this.difficulty = 'Medium',
    this.resumeSaved = false,
  });

  @override
  State<SudokuScreen> createState() => _SudokuScreenState();
}

class _SudokuScreenState extends State<SudokuScreen> {
  final _scoreService = ScoreService();

  late String _currentDifficulty;
  late List< List<int> > _board;
  late List< List<bool> > _isFixed;
  late List< List< Set<int> > > _notes;

  // Per-cell animation states
  late List< List<double> > _cellScale;
  late List< List<Color?> > _cellFlashColor;
  int _animGen = 0;

  int? _selectedRow;
  int? _selectedCol;
  bool _isNotesMode = false;
  bool _highlightSameNumbers = true;
  bool _isCompleted = false;
  bool _isLoading = true;

  Timer? _timer;
  int _elapsedSeconds = 0;

  int get _cellsToRemove {
    if (_currentDifficulty == 'Easy') return 28;
    if (_currentDifficulty == 'Hard') return 48;
    if (_currentDifficulty == 'Expert') return 55;
    return 38;
  }

  int get _basePoints {
    if (_currentDifficulty == 'Easy') return 50;
    if (_currentDifficulty == 'Hard') return 150;
    if (_currentDifficulty == 'Expert') return 220;
    return 100;
  }

  int get _targetSeconds {
    if (_currentDifficulty == 'Easy') return 120;   // 2 min
    if (_currentDifficulty == 'Hard') return 420;   // 7 min
    if (_currentDifficulty == 'Expert') return 600; // 10 min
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
    _currentDifficulty = widget.difficulty;
    _resetAnimGrids();
    _initGame();
  }

  void _resetAnimGrids() {
    _animGen++;
    _cellScale = List.generate(9, (_) => List.filled(9, 1.0));
    _cellFlashColor = List.generate(9, (_) => List.filled(9, null));
  }

  Future<void> _initGame() async {
    final assist = await LocalStorageService.getSudokuAssistEnabled();
    if (mounted) {
      setState(() => _highlightSameNumbers = assist);
    }
    if (widget.resumeSaved) {
      final saved = await LocalStorageService.loadGame('sudoku');
      if (saved != null && mounted) {
        try {
          _currentDifficulty = (saved['difficulty'] as String?) ?? widget.difficulty;
          _elapsedSeconds = (saved['elapsedSeconds'] as int?) ?? 0;
          _board = (saved['board'] as List)
              .map((row) => List<int>.from(row as List))
              .toList();
          _isFixed = (saved['isFixed'] as List)
              .map((row) => List<bool>.from(row as List))
              .toList();
          _notes = (saved['notes'] as List)
              .map(
                (row) => (row as List)
                    .map((cell) => Set<int>.from(cell as List))
                    .toList(),
              )
              .toList();

          setState(() {
            _isCompleted = false;
            _isLoading = false;
          });
          _startTimer(resetTime: false);
          return;
        } catch (_) {
          // Fall through to generate a fresh game if saved data is corrupted
        }
      }
    }
    _generateNewGame();
  }

  Future<void> _saveProgress() async {
    if (_isCompleted || _isLoading) return;
    await LocalStorageService.saveGame('sudoku', {
      'difficulty': _currentDifficulty,
      'elapsedSeconds': _elapsedSeconds,
      'board': _board,
      'isFixed': _isFixed,
      'notes': _notes
          .map((row) => row.map((cell) => cell.toList()).toList())
          .toList(),
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _saveProgress();
    super.dispose();
  }

  void _startTimer({bool resetTime = true}) {
    _timer?.cancel();
    if (resetTime) _elapsedSeconds = 0;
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
            Expanded(child: Text('Sudoku Guide')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Scoring & Speed Bonus', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text('• Current Difficulty: $_currentDifficulty (+$_basePoints Base RP)'),
            Text('• Target Time: ${_formatTime(_targetSeconds)}'),
            const Text('• Finish under target time to earn +10% up to +75% Speed Bonus RP.'),
            const Text('• No time penalty if you go over!'),
            const Divider(height: 20),
            const Text('Controls & Helpers', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            const Text('• Highlight Icon (Top): Highlights all matching numbers on the board.'),
            const Text('• Notes Mode: Add small candidate numbers to empty cells.'),
            const Text('• Leaving saves your progress automatically.'),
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
    _resetAnimGrids();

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
      _isLoading = false;
    });
    _startTimer(resetTime: true);
    _saveProgress();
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

  bool _isRowComplete(int row) {
    for (int c = 0; c < 9; c++) {
      if (_board[row][c] == 0 || _hasConflict(row, c)) return false;
    }
    return true;
  }

  bool _isColComplete(int col) {
    for (int r = 0; r < 9; r++) {
      if (_board[r][col] == 0 || _hasConflict(r, col)) return false;
    }
    return true;
  }

  bool _isBoxComplete(int row, int col) {
    final boxRow = (row ~/ 3) * 3;
    final boxCol = (col ~/ 3) * 3;
    for (int r = boxRow; r < boxRow + 3; r++) {
      for (int c = boxCol; c < boxCol + 3; c++) {
        if (_board[r][c] == 0 || _hasConflict(r, c)) return false;
      }
    }
    return true;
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

  bool _isBoardSolved() {
    for (int r = 0; r < 9; r++) {
      for (int c = 0; c < 9; c++) {
        if (_board[r][c] == 0 || _hasConflict(r, c)) return false;
      }
    }
    return true;
  }

  void _pulseCell(int r, int c, int delayMs, Color color, {double scale = 1.18}) {
    final gen = _animGen;
    Future.delayed(Duration(milliseconds: delayMs), () {
      if (!mounted || gen != _animGen) return;
      setState(() {
        _cellScale[r][c] = scale;
        _cellFlashColor[r][c] = color;
      });
      Future.delayed(const Duration(milliseconds: 220), () {
        if (!mounted || gen != _animGen) return;
        setState(() {
          _cellScale[r][c] = 1.0;
          _cellFlashColor[r][c] = null;
        });
      });
    });
  }

  void _triggerCompletionAnimations(int r, int c, int number) {
    bool anyMilestone = false;

    // 1. Row wave (radiating left & right from placed cell)
    if (_isRowComplete(r)) {
      anyMilestone = true;
      for (int col = 0; col < 9; col++) {
        final dist = (col - c).abs();
        _pulseCell(r, col, dist * 45, Colors.deepPurpleAccent.withValues(alpha: 0.65));
      }
    }

    // 2. Column wave (radiating up & down from placed cell; plays simultaneously with row!)
    if (_isColComplete(c)) {
      anyMilestone = true;
      for (int row = 0; row < 9; row++) {
        final dist = (row - r).abs();
        _pulseCell(row, c, dist * 45, Colors.deepPurpleAccent.withValues(alpha: 0.65));
      }
    }

    // 3. 3x3 Box diagonal wave (bottom-left to top-right)
    if (_isBoxComplete(r, c)) {
      anyMilestone = true;
      final boxRow = (r ~/ 3) * 3;
      final boxCol = (c ~/ 3) * 3;
      for (int br = 0; br < 3; br++) {
        for (int bc = 0; bc < 3; bc++) {
          final row = boxRow + br;
          final col = boxCol + bc;
          final diagStep = (2 - br) + bc; // 0 at bottom-left, 4 at top-right
          _pulseCell(row, col, diagStep * 65, Colors.tealAccent.withValues(alpha: 0.45));
        }
      }
    }

    // 4. All 9 of a single digit completed
    if (_isDigitCompleted(number)) {
      anyMilestone = true;
      int idx = 0;
      for (int row = 0; row < 9; row++) {
        for (int col = 0; col < 9; col++) {
          if (_board[row][col] == number) {
            _pulseCell(row, col, 90 + (idx * 35), Colors.amber.withValues(alpha: 0.6), scale: 1.22);
            idx++;
          }
        }
      }
    }

    if (anyMilestone) {
      LocalStorageService.triggerHaptic(heavy: true);
    }
  }

  void _triggerGrandFinaleAnimation() {
    LocalStorageService.triggerHaptic(heavy: true);
    for (int r = 0; r < 9; r++) {
      for (int c = 0; c < 9; c++) {
        final diagStep = r + c; // 0 at top-left -> 16 at bottom-right
        final color = diagStep.isEven
            ? Colors.amber.withValues(alpha: 0.65)
            : Colors.deepPurpleAccent.withValues(alpha: 0.7);
        _pulseCell(r, c, diagStep * 55, color, scale: 1.2);
      }
    }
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

    LocalStorageService.triggerHaptic(heavy: false);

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
      if (_isBoardSolved()) {
        _handleWin();
        return;
      } else if (!_hasConflict(r, c)) {
        _triggerCompletionAnimations(r, c, number);
      }
    }

    _saveProgress();
  }

  Future<void> _handleWin() async {
    _timer?.cancel();
    setState(() => _isCompleted = true);
    await LocalStorageService.clearGame('sudoku');

    // Play full 9x9 celebration wave first, delay score popup
    _triggerGrandFinaleAnimation();

    final double bonusRate = _calculateSpeedBonusRate();
    final int bonusPercent = (bonusRate * 100).round();
    final int speedBonus = (_basePoints * bonusRate).round();
    final int totalPoints = _basePoints + speedBonus;

    final savedFuture = _scoreService.addResolvePoints('Sudoku', totalPoints);
    await Future.delayed(const Duration(milliseconds: 1300));
    final saved = await savedFuture;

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
            Text('Difficulty: $_currentDifficulty'),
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

  Widget _buildNotesGrid(Set<int> cellNotes, Color noteColor) {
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
                    style: TextStyle(
                      fontSize: 9,
                      color: noteColor,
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
  if (_isLoading) {
    return const PuzzleBackground(
      child: Scaffold(body: Center(child: CircularProgressIndicator())),
    );
  }

  final isDark = Theme.of(context).brightness == Brightness.dark;
  final fixedTextColor = isDark ? Colors.white : AppTheme.inkDark;
  final noteColor = isDark ? Colors.white70 : Colors.black54;
  final thinBorder = isDark ? Colors.white24 : Colors.black26;
  final boardBg = isDark ? AppTheme.darkSurface : Colors.white.withValues(alpha: 0.94);
  final primary = Theme.of(context).colorScheme.primary;
  final userTextColor = primary;

  final selectedValue = (_selectedRow != null && _selectedCol != null)
      ? _board[_selectedRow!][_selectedCol!]
      : 0;

  return PopScope(
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) _saveProgress();
    },
    child: PuzzleBackground(
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Sudoku',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, height: 1.1),
              ),
              Text(
                '$_currentDifficulty • 9x9',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.65),
                ),
              ),
            ],
          ),
          actions: [
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.timer_outlined, size: 15, color: Color(0xFFD97706)),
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
                color: _highlightSameNumbers ? const Color(0xFFD97706) : Colors.grey,
              ),
              tooltip: _highlightSameNumbers
                  ? 'Highlight Same Numbers: ON'
                  : 'Highlight Same Numbers: OFF',
              onPressed: () {
                final nextVal = !_highlightSameNumbers;
                setState(() => _highlightSameNumbers = nextVal);
                LocalStorageService.setSudokuAssistEnabled(nextVal);
              },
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
                        color: boardBg,
                        border: Border.all(color: primary, width: 2.2),
                        boxShadow: const [
                          BoxShadow(color: Colors.black12, blurRadius: 8, offset: Offset(0, 3)),
                        ],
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
                          if (_cellFlashColor[r][c] != null) {
                            cellColor = _cellFlashColor[r][c]!;
                          } else if (isSelected) {
                            cellColor = primary.withValues(alpha: 0.28);
                          } else if (isSameNumber) {
                            cellColor = AppTheme.accentTurquoise.withValues(alpha: 0.30);
                          } else if (isHighlighted) {
                            cellColor = primary.withValues(alpha: 0.08);
                          }

                          return GestureDetector(
                            onTap: () => setState(() {
                              _selectedRow = r;
                              _selectedCol = c;
                            }),
                            child: AnimatedScale(
                              scale: _cellScale[r][c],
                              duration: const Duration(milliseconds: 180),
                              curve: Curves.easeOutBack,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                decoration: BoxDecoration(
                                  color: cellColor,
                                  border: Border(
                                    right: BorderSide(
                                      color: (c == 2 || c == 5)
                                          ? primary
                                          : thinBorder,
                                      width: (c == 2 || c == 5) ? 2 : 0.6,
                                    ),
                                    bottom: BorderSide(
                                      color: (r == 2 || r == 5)
                                          ? primary
                                          : thinBorder,
                                      width: (r == 2 || r == 5) ? 2 : 0.6,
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
                                                : FontWeight.w600,
                                            color: isConflict
                                                ? Colors.redAccent
                                                : _isFixed[r][c]
                                                    ? fixedTextColor
                                                    : userTextColor,
                                          ),
                                        ),
                                      )
                                    : (cellNotes.isNotEmpty
                                        ? _buildNotesGrid(cellNotes, noteColor)
                                        : null),
                              ),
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
                                        backgroundColor: isDark ? Colors.white10 : Colors.black12,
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
      ),
    ),
  );
}
}