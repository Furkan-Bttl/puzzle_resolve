import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../services/score_service.dart';
import '../services/local_storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/puzzle_background.dart';

class NonogramScreen extends StatefulWidget {
  final String difficulty;
  final bool resumeSaved;

  const NonogramScreen({
    super.key,
    this.difficulty = 'Easy',
    this.resumeSaved = false,
  });

  @override
  State<NonogramScreen> createState() => _NonogramScreenState();
}

class _NonogramScreenState extends State<NonogramScreen> {
  final _scoreService = ScoreService();

  late String _currentDifficulty;
  late int _size;
  late List< List<int> > _board;
  late List< List<int> > _rowClues;
  late List< List<int> > _colClues;
  late List< List<double> > _cellScale;

  bool _isFillMode = true;
  bool _autoXEnabled = true;
  bool _isCompleted = false;
  bool _isLoading = true;

  // Drag & Axis Lock state
  int? _dragTargetState;
  int? _dragSourceState;
  int? _dragStartRow;
  int? _dragStartCol;
  String? _dragAxis; // 'row' or 'col'

  Timer? _timer;
  int _elapsedSeconds = 0;

  int get _basePoints {
    if (_currentDifficulty == 'Easy') return 50;
    if (_currentDifficulty == 'Hard') return 150;
    return 100;
  }

  int get _targetSeconds {
    if (_currentDifficulty == 'Easy') return 60;  // 1 min (5x5)
    if (_currentDifficulty == 'Hard') return 360; // 6 min (10x10)
    return 180; // 3 min (7x7)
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
    _size = _sizeForDifficulty(_currentDifficulty);
    _initGame();
  }

  int _sizeForDifficulty(String diff) {
    if (diff == 'Easy') return 5;
    if (diff == 'Hard') return 10;
    return 7;
  }

  Future<void> _initGame() async {
    _autoXEnabled = await LocalStorageService.getNonogramAutoX();

    if (widget.resumeSaved) {
      final saved = await LocalStorageService.loadGame('nonogram');
      if (saved != null && mounted) {
        try {
          _currentDifficulty = (saved['difficulty'] as String?) ?? widget.difficulty;
          _size = (saved['size'] as int?) ?? _sizeForDifficulty(_currentDifficulty);
          _elapsedSeconds = (saved['elapsedSeconds'] as int?) ?? 0;
          _board = (saved['board'] as List)
              .map((r) => List<int>.from(r as List))
              .toList();
          _rowClues = (saved['rowClues'] as List)
              .map((r) => List<int>.from(r as List))
              .toList();
          _colClues = (saved['colClues'] as List)
              .map((c) => List<int>.from(c as List))
              .toList();
          _cellScale = List.generate(_size, (_) => List.filled(_size, 1.0));

          setState(() {
            _isCompleted = false;
            _isLoading = false;
          });
          _startTimer(resetTime: false);
          return;
        } catch (_) {
          // Fall through to generate a new game
        }
      }
    }
    _generateNewGame();
  }

  Future<void> _saveProgress() async {
    if (_isCompleted || _isLoading) return;
    await LocalStorageService.saveGame('nonogram', {
      'difficulty': _currentDifficulty,
      'size': _size,
      'elapsedSeconds': _elapsedSeconds,
      'board': _board,
      'rowClues': _rowClues,
      'colClues': _colClues,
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
            Expanded(child: Text('Nonogram Guide')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Scoring & Speed Bonus', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text('• Current Difficulty: $_currentDifficulty (${_size}x$_size, +$_basePoints Base RP)'),
            Text('• Target Time: ${_formatTime(_targetSeconds)}'),
            const Text('• Finish under target time to earn +10% up to +75% Speed Bonus RP.'),
            const Text('• No time penalty if you go over!'),
            const Divider(height: 20),
            const Text('Controls & Helpers', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            const Text('• Drag along a row or column—axis locks automatically.'),
            const Text('• Fill never overwrites X marks, and X never overwrites filled cells.'),
            const Text('• Auto-X fills remaining empty cells automatically when a line is solved.'),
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

  List<int> _computeClues(List<bool> line) {
    final clues = <int>[];
    int count = 0;
    for (final cell in line) {
      if (cell) {
        count++;
      } else if (count > 0) {
        clues.add(count);
        count = 0;
      }
    }
    if (count > 0) clues.add(count);
    return clues.isEmpty ? [0] : clues;
  }

  bool _listEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  // Fast line-logic solver: guarantees unique & human-solvable puzzles for 5x5, 7x7, 10x10
  bool _isUniquelySolvableByLogic(
    List< List<int> > rowClues,
    List< List<int> > colClues,
    int n,
  ) {
    // 0 = unknown, 1 = filled, -1 = empty
    final grid = List.generate(n, (_) => List.filled(n, 0));

    List< List<int> > generateValidLines(List<int> clues, List<int> current) {
      final results = < List<int> >[];
      final line = List<int>.filled(n, -1);

      void place(int clueIdx, int startPos) {
        if (clueIdx == clues.length) {
          for (int i = startPos; i < n; i++) {
            if (current[i] == 1) return;
            line[i] = -1;
          }
          results.add(List<int>.from(line));
          return;
        }

        final len = clues[clueIdx];
        int remainingMin = 0;
        for (int k = clueIdx + 1; k < clues.length; k++) {
          remainingMin += clues[k] + 1;
        }
        final maxStart = n - len - remainingMin;

        for (int pos = startPos; pos <= maxStart; pos++) {
          bool ok = true;
          for (int i = startPos; i < pos; i++) {
            if (current[i] == 1) {
              ok = false;
              break;
            }
            line[i] = -1;
          }
          if (!ok) break;

          for (int i = pos; i < pos + len; i++) {
            if (current[i] == -1) {
              ok = false;
              break;
            }
            line[i] = 1;
          }
          if (!ok) continue;

          if (pos + len < n) {
            if (current[pos + len] == 1) continue;
            line[pos + len] = -1;
            place(clueIdx + 1, pos + len + 1);
          } else {
            place(clueIdx + 1, pos + len);
          }
        }
      }

      place(0, 0);
      return results;
    }

    bool changed = true;
    while (changed) {
      changed = false;

      // Solve rows
      for (int r = 0; r < n; r++) {
        if (!grid[r].contains(0)) continue;
        final valid = generateValidLines(rowClues[r], grid[r]);
        if (valid.isEmpty) return false;
        for (int c = 0; c < n; c++) {
          if (grid[r][c] != 0) continue;
          final first = valid[0][c];
          bool allSame = true;
          for (int k = 1; k < valid.length; k++) {
            if (valid[k][c] != first) {
              allSame = false;
              break;
            }
          }
          if (allSame) {
            grid[r][c] = first;
            changed = true;
          }
        }
      }

      // Solve columns
      for (int c = 0; c < n; c++) {
        final col = List.generate(n, (r) => grid[r][c]);
        if (!col.contains(0)) continue;
        final valid = generateValidLines(colClues[c], col);
        if (valid.isEmpty) return false;
        for (int r = 0; r < n; r++) {
          if (grid[r][c] != 0) continue;
          final first = valid[0][r];
          bool allSame = true;
          for (int k = 1; k < valid.length; k++) {
            if (valid[k][r] != first) {
              allSame = false;
              break;
            }
          }
          if (allSame) {
            grid[r][c] = first;
            changed = true;
          }
        }
      }
    }

    for (int r = 0; r < n; r++) {
      if (grid[r].contains(0)) return false;
    }
    return true;
  }

  void _generateNewGame() {
    final rand = Random();
    final totalCells = _size * _size;
    int attempts = 0;

    while (true) {
      attempts++;
      int filledCount = 0;
      final double fillProb = _size == 10 ? 0.62 : 0.58;

      final solution = List.generate(_size, (_) {
        return List.generate(_size, (_) {
          final filled = rand.nextDouble() < fillProb;
          if (filled) filledCount++;
          return filled;
        });
      });

      if (filledCount < (totalCells * 0.45) || filledCount > (totalCells * 0.74)) {
        continue;
      }

      final rowClues = List.generate(_size, (r) => _computeClues(solution[r]));
      final colClues = List.generate(
        _size,
        (c) => _computeClues(List.generate(_size, (r) => solution[r][c])),
      );

      // Strictly forbid any [0] row or column
      final hasZero = rowClues.any((c) => c.length == 1 && c[0] == 0) ||
          colClues.any((c) => c.length == 1 && c[0] == 0);
      if (hasZero) continue;

      if (_isUniquelySolvableByLogic(rowClues, colClues, _size) || attempts > 250) {
        _rowClues = rowClues;
        _colClues = colClues;
        break;
      }
    }

    setState(() {
      _board = List.generate(_size, (_) => List.filled(_size, 0));
      _cellScale = List.generate(_size, (_) => List.filled(_size, 1.0));
      _isCompleted = false;
      _isLoading = false;
      _resetDragState();
    });
    _startTimer(resetTime: true);
    _saveProgress();
  }

  void _resetDragState() {
    _dragTargetState = null;
    _dragSourceState = null;
    _dragStartRow = null;
    _dragStartCol = null;
    _dragAxis = null;
  }

  bool _isRowSatisfied(int r) {
    final current = _computeClues(
      List.generate(_size, (c) => _board[r][c] == 1),
    );
    return _listEquals(current, _rowClues[r]);
  }

  bool _isColSatisfied(int c) {
    final current = _computeClues(
      List.generate(_size, (r) => _board[r][c] == 1),
    );
    return _listEquals(current, _colClues[c]);
  }

  void _pulseCell(int r, int c, int delayMs) {
    Future.delayed(Duration(milliseconds: delayMs), () {
      if (!mounted) return;
      setState(() => _cellScale[r][c] = 1.15);
      Future.delayed(const Duration(milliseconds: 160), () {
        if (!mounted) return;
        setState(() => _cellScale[r][c] = 1.0);
      });
    });
  }

  void _animateLineComplete({int? row, int? col}) {
    LocalStorageService.triggerHaptic(heavy: true);
    if (row != null) {
      for (int c = 0; c < _size; c++) {
        _pulseCell(row, c, c * 30);
      }
    }
    if (col != null) {
      for (int r = 0; r < _size; r++) {
        _pulseCell(r, col, r * 30);
      }
    }
  }

  void _fillRowWithX(int r) {
    if (_isCompleted || !_isRowSatisfied(r)) return;
    setState(() {
      for (int c = 0; c < _size; c++) {
        if (_board[r][c] == 0) _board[r][c] = 2;
      }
    });
    _saveProgress();
  }

  void _fillColWithX(int c) {
    if (_isCompleted || !_isColSatisfied(c)) return;
    setState(() {
      for (int r = 0; r < _size; r++) {
        if (_board[r][c] == 0) _board[r][c] = 2;
      }
    });
    _saveProgress();
  }

  void _handlePointer(Offset localPos, double cellSize, {required bool isStart}) {
    if (_isCompleted) return;

    int c = (localPos.dx / cellSize).floor();
    int r = (localPos.dy / cellSize).floor();
    if (r < 0 || r >= _size || c < 0 || c >= _size) return;

    if (isStart) {
      _dragStartRow = r;
      _dragStartCol = c;
      _dragAxis = null;

      final current = _board[r][c];
      if (_isFillMode) {
        // Fill mode never overwrites X marks (2)
        if (current == 2) {
          _dragTargetState = null;
          return;
        }
        _dragSourceState = current;
        _dragTargetState = (current == 1) ? 0 : 1;
      } else {
        // Mark X mode never overwrites filled cells (1)
        if (current == 1) {
          _dragTargetState = null;
          return;
        }
        _dragSourceState = current;
        _dragTargetState = (current == 2) ? 0 : 2;
      }
    } else {
      // Axis Lock: once user moves horizontally or vertically, lock to that line
      if (_dragStartRow != null && _dragStartCol != null) {
        if (_dragAxis == null && (r != _dragStartRow || c != _dragStartCol)) {
          final dr = (r - _dragStartRow!).abs();
          final dc = (c - _dragStartCol!).abs();
          _dragAxis = dc >= dr ? 'row' : 'col';
        }
        if (_dragAxis == 'row') r = _dragStartRow!;
        if (_dragAxis == 'col') c = _dragStartCol!;
      }
    }

    if (_dragTargetState == null || _dragSourceState == null) return;

    // Only modify cells matching the initial source state (prevents overwriting X with Fill or vice versa)
    if (_board[r][c] == _dragSourceState) {
      final wasRowDone = _isRowSatisfied(r);
      final wasColDone = _isColSatisfied(c);

      LocalStorageService.triggerHaptic(heavy: false);
      setState(() {
        _board[r][c] = _dragTargetState!;
      });
      _pulseCell(r, c, 0);

      final isRowDoneNow = _isRowSatisfied(r);
      final isColDoneNow = _isColSatisfied(c);

      if (!wasRowDone && isRowDoneNow) {
        if (_autoXEnabled) _fillRowWithX(r);
        _animateLineComplete(row: r);
      }
      if (!wasColDone && isColDoneNow) {
        if (_autoXEnabled) _fillColWithX(c);
        _animateLineComplete(col: c);
      }

      _checkWin();
      _saveProgress();
    }
  }

  Future<void> _checkWin() async {
    for (int i = 0; i < _size; i++) {
      if (!_isRowSatisfied(i) || !_isColSatisfied(i)) return;
    }

    _timer?.cancel();
    setState(() => _isCompleted = true);
    await LocalStorageService.clearGame('nonogram');

    final double bonusRate = _calculateSpeedBonusRate();
    final int bonusPercent = (bonusRate * 100).round();
    final int speedBonus = (_basePoints * bonusRate).round();
    final int totalPoints = _basePoints + speedBonus;

    final saved = await _scoreService.addResolvePoints('Nonogram', totalPoints);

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
            Text('Difficulty: $_currentDifficulty (${_size}x$_size)'),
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

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const PuzzleBackground(
        child: Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }

    final primary = Theme.of(context).colorScheme.primary;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final clueColor = isDark ? Colors.white : AppTheme.inkDark;
    final doneClueColor = Theme.of(context).colorScheme.secondary;
    final emptyCellBg = isDark ? Colors.white.withValues(alpha: 0.08) : Colors.white.withValues(alpha: 0.92);
    final emptyCellBorder = isDark ? Colors.white24 : Colors.black26;

    final double clueSize = _size == 10 ? 54 : 58;
    final double clueFontSize = _size == 10 ? 11 : (_size == 7 ? 13 : 15);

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
                  'Nonogram',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, height: 1.1),
                ),
                Text(
                  '$_currentDifficulty • ${_size}x$_size',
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
                  Icons.auto_fix_high,
                  color: _autoXEnabled ? AppTheme.accentTurquoise : Colors.grey,
                ),
                tooltip: _autoXEnabled ? 'Auto-X: ON' : 'Auto-X: OFF',
                onPressed: () async {
                  final next = !_autoXEnabled;
                  setState(() => _autoXEnabled = next);
                  await LocalStorageService.setNonogramAutoX(next);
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
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final gridWidth = constraints.maxWidth - clueSize - 6;
                    final cellSize = gridWidth / _size;

                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // COLUMN CLUES
                        Row(
                          children: [
                            SizedBox(width: clueSize),
                            ...List.generate(_size, (c) {
                              final done = _isColSatisfied(c);
                              return GestureDetector(
                                onTap: () => _fillColWithX(c),
                                child: Container(
                                  width: cellSize,
                                  height: clueSize + 10,
                                  alignment: Alignment.bottomCenter,
                                  padding: const EdgeInsets.only(bottom: 4),
                                  color: Colors.transparent,
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: _colClues[c]
                                        .map(
                                          (n) => Text(
                                            '$n',
                                            style: TextStyle(
                                              fontSize: clueFontSize,
                                              fontWeight: FontWeight.bold,
                                              height: 1.05,
                                              color: done ? doneClueColor : clueColor,
                                            ),
                                          ),
                                        )
                                        .toList(),
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),

                        // ROW CLUES + DRAGGABLE AXIS-LOCKED GRID
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Column(
                              children: List.generate(_size, (r) {
                                final rowDone = _isRowSatisfied(r);
                                return GestureDetector(
                                  onTap: () => _fillRowWithX(r),
                                  child: Container(
                                    width: clueSize,
                                    height: cellSize,
                                    alignment: Alignment.centerRight,
                                    padding: const EdgeInsets.only(right: 6),
                                    color: Colors.transparent,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerRight,
                                      child: Text(
                                        _rowClues[r].join(' '),
                                        style: TextStyle(
                                          fontSize: clueFontSize,
                                          fontWeight: FontWeight.bold,
                                          color: rowDone ? doneClueColor : clueColor,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ),
                            GestureDetector(
                              onPanDown: (details) => _handlePointer(
                                details.localPosition,
                                cellSize,
                                isStart: true,
                              ),
                              onPanUpdate: (details) => _handlePointer(
                                details.localPosition,
                                cellSize,
                                isStart: false,
                              ),
                              onPanEnd: (_) => _resetDragState(),
                              onPanCancel: _resetDragState,
                              child: SizedBox(
                                width: gridWidth,
                                height: gridWidth,
                                child: Column(
                                  children: List.generate(_size, (r) {
                                    return Row(
                                      children: List.generate(_size, (c) {
                                        final state = _board[r][c];
                                        final bool thickRight = _size == 10 && c == 4;
                                        final bool thickBottom = _size == 10 && r == 4;

                                        return Container(
                                          width: cellSize,
                                          height: cellSize,
                                          padding: EdgeInsets.only(
                                            left: 1,
                                            top: 1,
                                            right: thickRight ? 3 : 1,
                                            bottom: thickBottom ? 3 : 1,
                                          ),
                                          child: AnimatedScale(
                                            scale: _cellScale[r][c],
                                            duration: const Duration(milliseconds: 140),
                                            curve: Curves.easeOutBack,
                                            child: Container(
                                              decoration: BoxDecoration(
                                                color: state == 1
                                                    ? primary
                                                    : emptyCellBg,
                                                borderRadius: BorderRadius.circular(_size == 10 ? 3 : 6),
                                                border: Border.all(
                                                  color: state == 1
                                                      ? primary
                                                      : emptyCellBorder,
                                                ),
                                              ),
                                              child: state == 2
                                                  ? Center(
                                                      child: Icon(
                                                        Icons.close,
                                                        color: Colors.redAccent,
                                                        size: cellSize * 0.55,
                                                      ),
                                                    )
                                                  : null,
                                            ),
                                          ),
                                        );
                                      }),
                                    );
                                  }),
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 24),

                        // SINGLE ONE-HANDED MODE SWITCH BUTTON
                        GestureDetector(
                          onTap: () {
                            LocalStorageService.triggerHaptic(heavy: false);
                            setState(() => _isFillMode = !_isFillMode);
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: 210,
                            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
                            decoration: BoxDecoration(
                              color: _isFillMode
                                  ? primary
                                  : Colors.redAccent.withValues(alpha: 0.9),
                              borderRadius: BorderRadius.circular(28),
                              boxShadow: [
                                BoxShadow(
                                  color: (_isFillMode ? primary : Colors.redAccent)
                                      .withValues(alpha: 0.35),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  _isFillMode ? Icons.square : Icons.close,
                                  color: Colors.white,
                                  size: 22,
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  _isFillMode ? 'Mode: Fill' : 'Mode: Mark X',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(Icons.swap_horiz, color: Colors.white70, size: 18),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}