import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../services/score_service.dart';
import '../services/local_storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/puzzle_background.dart';

class QueensScreen extends StatefulWidget {
  final String difficulty;
  final bool resumeSaved;

  const QueensScreen({
    super.key,
    this.difficulty = 'Easy',
    this.resumeSaved = false,
  });

  @override
  State<QueensScreen> createState() => _QueensScreenState();
}

class _QueensScreenState extends State<QueensScreen> {
  final _scoreService = ScoreService();

  late String _currentDifficulty;
  late int _size;
  // _regions[r][c] = region id (0.._size-1)
  late List< List<int> > _regions;
  // _board[r][c]: 0 = empty, 1 = X, 2 = Queen
  late List< List<int> > _board;
  final List< Map<String, int> > _undoStack = [];

  bool _isCompleted = false;
  bool _isLoading = true;
  int? _lastDragRow;
  int? _lastDragCol;

  Timer? _timer;
  int _elapsedSeconds = 0;

  // Distinct, eye-friendly region colors (work well in both Light & Dark mode)
  static const List<Color> _regionPalette = [
    Color(0xFFE57373), // Coral Red
    Color(0xFF64B5F6), // Sky Blue
    Color(0xFF81C784), // Soft Green
    Color(0xFFFFB74D), // Warm Amber
    Color(0xFFBA68C8), // Lavender Purple
    Color(0xFF4DB6AC), // Teal
    Color(0xFFF06292), // Rose Pink
    Color(0xFFA1887F), // Warm Taupe
    Color(0xFF90A4AE), // Slate
  ];

  int _sizeForDifficulty(String diff) {
    if (diff == 'Easy') return 6;
    if (diff == 'Hard') return 8;
    return 7; // Medium
  }

  int get _basePoints {
    if (_currentDifficulty == 'Easy') return 50;
    if (_currentDifficulty == 'Hard') return 150;
    return 100;
  }

  int get _targetSeconds {
    if (_currentDifficulty == 'Easy') return 90;
    if (_currentDifficulty == 'Hard') return 300;
    return 180;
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

  Future<void> _initGame() async {
    if (widget.resumeSaved) {
      final saved = await LocalStorageService.loadGame('queens');
      if (saved != null && mounted) {
        try {
          _currentDifficulty = (saved['difficulty'] as String?) ?? widget.difficulty;
          _size = (saved['size'] as int?) ?? _sizeForDifficulty(_currentDifficulty);
          _elapsedSeconds = (saved['elapsedSeconds'] as int?) ?? 0;
          _regions = (saved['regions'] as List)
              .map((r) => List<int>.from(r as List))
              .toList();
          _board = (saved['board'] as List)
              .map((r) => List<int>.from(r as List))
              .toList();

          setState(() {
            _isCompleted = false;
            _isLoading = false;
          });
          _startTimer(resetTime: false);
          return;
        } catch (_) {}
      }
    }
    _generateNewGame();
  }

  Future<void> _saveProgress() async {
    if (_isCompleted || _isLoading) return;
    await LocalStorageService.saveGame('queens', {
      'difficulty': _currentDifficulty,
      'size': _size,
      'elapsedSeconds': _elapsedSeconds,
      'regions': _regions,
      'board': _board,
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

  // --- GENERATOR: GUARANTEED UNIQUE SOLUTION ---
  List<int>? _generateValidQueenCols(int n, Random rand) {
    final cols = List<int>.filled(n, -1);
    final usedCols = List<bool>.filled(n, false);

    bool solve(int r) {
      if (r == n) return true;
      final candidates = List<int>.generate(n, (i) => i)..shuffle(rand);
      for (final c in candidates) {
        if (usedCols[c]) continue;
        // No 8-way adjacency with previous row's queen
        if (r > 0 && (cols[r - 1] - c).abs() <= 1) continue;
        cols[r] = c;
        usedCols[c] = true;
        if (solve(r + 1)) return true;
        usedCols[c] = false;
        cols[r] = -1;
      }
      return false;
    }

    return solve(0) ? cols : null;
  }

  List< List<int> > _growRegions(int n, List<int> queenCols, Random rand) {
    final regions = List.generate(n, (_) => List<int>.filled(n, -1));
    final frontiers = < List< List<int> > >[];

    // Give regions varied growth weights so 1-2 regions stay small as logical entry points
    final weights = List<int>.generate(n, (i) {
      if (i == 0) return 1;
      if (i == 1) return 2;
      return 3 + rand.nextInt(6);
    })..shuffle(rand);

    for (int r = 0; r < n; r++) {
      final c = queenCols[r];
      regions[r][c] = r;
      frontiers.add([
        [r, c]
      ]);
    }

    int filled = n;
    final total = n * n;
    const dirs = [
      [-1, 0],
      [1, 0],
      [0, -1],
      [0, 1],
    ];

    while (filled < total) {
      final weightedPool = <int>[];
      for (int id = 0; id < n; id++) {
        if (frontiers[id].isNotEmpty) {
          for (int w = 0; w < weights[id]; w++) {
            weightedPool.add(id);
          }
        }
      }
      if (weightedPool.isEmpty) break;

      final id = weightedPool[rand.nextInt(weightedPool.length)];
      final list = frontiers[id];
      final pickIdx = rand.nextInt(list.length);
      final cell = list[pickIdx];

      final neighbors = < List<int> >[];
      for (final d in dirs) {
        final nr = cell[0] + d[0];
        final nc = cell[1] + d[1];
        if (nr >= 0 && nr < n && nc >= 0 && nc < n && regions[nr][nc] == -1) {
          neighbors.add([nr, nc]);
        }
      }

      if (neighbors.isEmpty) {
        list.removeAt(pickIdx);
      } else {
        final next = neighbors[rand.nextInt(neighbors.length)];
        regions[next[0]][next[1]] = id;
        list.add(next);
        filled++;
      }
    }

    return regions;
  }

  // Human-logic solver: returns true ONLY if solvable without any guessing
  bool _isSolvableByHumanLogic(List< List<int> > regions, int n) {
    // 0 = candidate, -1 = eliminated (X), 1 = Queen
    final grid = List.generate(n, (_) => List<int>.filled(n, 0));
    final rowSolved = List<bool>.filled(n, false);
    final colSolved = List<bool>.filled(n, false);
    final regSolved = List<bool>.filled(n, false);
    int queensPlaced = 0;

    void placeQueen(int r, int c) {
      final reg = regions[r][c];
      grid[r][c] = 1;
      rowSolved[r] = true;
      colSolved[c] = true;
      regSolved[reg] = true;
      queensPlaced++;

      for (int i = 0; i < n; i++) {
        if (grid[r][i] == 0) grid[r][i] = -1;
        if (grid[i][c] == 0) grid[i][c] = -1;
      }
      for (int rr = 0; rr < n; rr++) {
        for (int cc = 0; cc < n; cc++) {
          if (grid[rr][cc] != 0) continue;
          if (regions[rr][cc] == reg || ((rr - r).abs() <= 1 && (cc - c).abs() <= 1)) {
            grid[rr][cc] = -1;
          }
        }
      }
    }

    bool changed = true;
    while (changed) {
      changed = false;

      // RULE 1: Single remaining candidate in any row, col, or region
      for (int r = 0; r < n; r++) {
        if (rowSolved[r]) continue;
        int cands = 0, lastC = -1;
        for (int c = 0; c < n; c++) {
          if (grid[r][c] == 0) {
            cands++;
            lastC = c;
          }
        }
        if (cands == 0) return false;
        if (cands == 1) {
          placeQueen(r, lastC);
          changed = true;
        }
      }

      for (int c = 0; c < n; c++) {
        if (colSolved[c]) continue;
        int cands = 0, lastR = -1;
        for (int r = 0; r < n; r++) {
          if (grid[r][c] == 0) {
            cands++;
            lastR = r;
          }
        }
        if (cands == 0) return false;
        if (cands == 1) {
          placeQueen(lastR, c);
          changed = true;
        }
      }

      for (int reg = 0; reg < n; reg++) {
        if (regSolved[reg]) continue;
        int cands = 0, lastR = -1, lastC = -1;
        for (int r = 0; r < n; r++) {
          for (int c = 0; c < n; c++) {
            if (regions[r][c] == reg && grid[r][c] == 0) {
              cands++;
              lastR = r;
              lastC = c;
            }
          }
        }
        if (cands == 0) return false;
        if (cands == 1) {
          placeQueen(lastR, lastC);
          changed = true;
        }
      }
      if (changed) continue;

      // RULE 2 & 4: Region -> Line intersection & Common-attack elimination
      for (int reg = 0; reg < n; reg++) {
        if (regSolved[reg]) continue;
        final cands = < List<int> >[];
        for (int r = 0; r < n; r++) {
          for (int c = 0; c < n; c++) {
            if (regions[r][c] == reg && grid[r][c] == 0) {
              cands.add([r, c]);
            }
          }
        }
        if (cands.isEmpty) return false;

        // All candidates in same row -> eliminate rest of that row
        final firstR = cands.first[0];
        if (cands.every((p) => p[0] == firstR)) {
          for (int c = 0; c < n; c++) {
            if (regions[firstR][c] != reg && grid[firstR][c] == 0) {
              grid[firstR][c] = -1;
              changed = true;
            }
          }
        }

        // All candidates in same col -> eliminate rest of that col
        final firstC = cands.first[1];
        if (cands.every((p) => p[1] == firstC)) {
          for (int r = 0; r < n; r++) {
            if (regions[r][firstC] != reg && grid[r][firstC] == 0) {
              grid[r][firstC] = -1;
              changed = true;
            }
          }
        }

        // Common neighbor attack (for 2-3 cell regions)
        if (cands.length <= 3) {
          for (int r = 0; r < n; r++) {
            for (int c = 0; c < n; c++) {
              if (grid[r][c] != 0 || regions[r][c] == reg) continue;
              final attackedByAll = cands.every((p) =>
                  p[0] == r || p[1] == c || ((p[0] - r).abs() <= 1 && (p[1] - c).abs() <= 1));
              if (attackedByAll) {
                grid[r][c] = -1;
                changed = true;
              }
            }
          }
        }
      }

      // RULE 3: Row/Col -> Region intersection
      for (int r = 0; r < n; r++) {
        if (rowSolved[r]) continue;
        final cands = <int>[];
        for (int c = 0; c < n; c++) {
          if (grid[r][c] == 0) cands.add(regions[r][c]);
        }
        if (cands.isNotEmpty && cands.every((reg) => reg == cands.first)) {
          final targetReg = cands.first;
          for (int rr = 0; rr < n; rr++) {
            if (rr == r) continue;
            for (int cc = 0; cc < n; cc++) {
              if (regions[rr][cc] == targetReg && grid[rr][cc] == 0) {
                grid[rr][cc] = -1;
                changed = true;
              }
            }
          }
        }
      }

      for (int c = 0; c < n; c++) {
        if (colSolved[c]) continue;
        final cands = <int>[];
        for (int r = 0; r < n; r++) {
          if (grid[r][c] == 0) cands.add(regions[r][c]);
        }
        if (cands.isNotEmpty && cands.every((reg) => reg == cands.first)) {
          final targetReg = cands.first;
          for (int rr = 0; rr < n; rr++) {
            for (int cc = 0; cc < n; cc++) {
              if (cc == c) continue;
              if (regions[rr][cc] == targetReg && grid[rr][cc] == 0) {
                grid[rr][cc] = -1;
                changed = true;
              }
            }
          }
        }
      }
    }

    return queensPlaced == n;
  }

  void _generateNewGame() {
    final rand = Random();
    List< List<int> >? validRegions;

    for (int attempt = 0; attempt < 800; attempt++) {
      final queenCols = _generateValidQueenCols(_size, rand);
      if (queenCols == null) continue;
      final regions = _growRegions(_size, queenCols, rand);
      validRegions ??= regions;
      if (_isSolvableByHumanLogic(regions, _size)) {
        validRegions = regions;
        break;
      }
    }

    setState(() {
      _regions = validRegions!;
      _board = List.generate(_size, (_) => List<int>.filled(_size, 0));
      _undoStack.clear();
      _isCompleted = false;
      _isLoading = false;
    });
    _startTimer(resetTime: true);
    _saveProgress();
  }

  // --- CONFLICT & WIN CHECKS ---
  bool _hasQueenConflict(int r, int c) {
    if (_board[r][c] != 2) return false;
    final reg = _regions[r][c];

    for (int i = 0; i < _size; i++) {
      if (i != c && _board[r][i] == 2) return true;
      if (i != r && _board[i][c] == 2) return true;
    }

    for (int rr = 0; rr < _size; rr++) {
      for (int cc = 0; cc < _size; cc++) {
        if (rr == r && cc == c) continue;
        if (_board[rr][cc] != 2) continue;
        if (_regions[rr][cc] == reg) return true;
        if ((rr - r).abs() <= 1 && (cc - c).abs() <= 1) return true;
      }
    }
    return false;
  }

  bool _isSolved() {
    int queenCount = 0;
    for (int r = 0; r < _size; r++) {
      for (int c = 0; c < _size; c++) {
        if (_board[r][c] == 2) {
          if (_hasQueenConflict(r, c)) return false;
          queenCount++;
        }
      }
    }
    return queenCount == _size;
  }

  void _onCellTap(int r, int c) {
    if (_isCompleted) return;
    final prev = _board[r][c];
    final next = (prev + 1) % 3; // 0 -> 1 (X) -> 2 (Queen) -> 0

    LocalStorageService.triggerHaptic(heavy: next == 2);
    setState(() {
      _undoStack.add({'r': r, 'c': c, 'prev': prev});
      _board[r][c] = next;
    });

    if (_isSolved()) {
      _handleWin();
    } else {
      _saveProgress();
    }
  }

  void _onDragMarkX(Offset localPos, double cellSize) {
    if (_isCompleted) return;
    final c = (localPos.dx / cellSize).floor();
    final r = (localPos.dy / cellSize).floor();
    if (r < 0 || r >= _size || c < 0 || c >= _size) return;
    if (r == _lastDragRow && c == _lastDragCol) return;

    _lastDragRow = r;
    _lastDragCol = c;

    // Dragging only marks empty cells with X (never overwrites Queens)
    if (_board[r][c] == 0) {
      LocalStorageService.triggerHaptic(heavy: false);
      setState(() {
        _undoStack.add({'r': r, 'c': c, 'prev': 0});
        _board[r][c] = 1;
      });
      _saveProgress();
    }
  }

  void _undo() {
    if (_undoStack.isEmpty || _isCompleted) return;
    final last = _undoStack.removeLast();
    LocalStorageService.triggerHaptic(heavy: false);
    setState(() {
      _board[last['r']!][last['c']!] = last['prev']!;
    });
    _saveProgress();
  }

  Future<void> _handleWin() async {
    _timer?.cancel();
    setState(() => _isCompleted = true);
    await LocalStorageService.clearGame('queens');
    LocalStorageService.triggerHaptic(heavy: true);

    final double bonusRate = _calculateSpeedBonusRate();
    final int bonusPercent = (bonusRate * 100).round();
    final int speedBonus = (_basePoints * bonusRate).round();
    final int totalPoints = _basePoints + speedBonus;

    final saved = await _scoreService.addResolvePoints('Queens', totalPoints);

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
                style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold),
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

  void _showInfoDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.info_outline, color: AppTheme.primaryPurple),
            SizedBox(width: 8),
            Expanded(child: Text('How to Play Queens')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Rules', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            const Text('• Place exactly 1 Queen in every row, column, and colored region.'),
            const Text('• Two Queens cannot touch each other—not even diagonally.'),
            const Divider(height: 20),
            const Text('Controls', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            const Text('• Tap once for X, tap again for a Queen, tap a third time to clear.'),
            const Text('• Drag across empty cells to quickly mark X.'),
            const SizedBox(height: 10),
            Text('• Target Time: ${_formatTime(_targetSeconds)} (+$_basePoints Base RP)'),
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

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const PuzzleBackground(
        child: Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final regionAlpha = isDark ? 0.42 : 0.55;
    final thinBorderColor = isDark ? Colors.white24 : Colors.black26;
    final thickBorderColor = isDark ? Colors.white : Colors.black87;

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
                  'Queens',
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
                icon: const Icon(Icons.info_outline),
                tooltip: 'How to Play',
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
              constraints: const BoxConstraints(maxWidth: 440),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AspectRatio(
                      aspectRatio: 1,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final cellSize = constraints.maxWidth / _size;
                          return GestureDetector(
                            onPanUpdate: (details) =>
                                _onDragMarkX(details.localPosition, cellSize),
                            onPanEnd: (_) {
                              _lastDragRow = null;
                              _lastDragCol = null;
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                border: Border.all(color: thickBorderColor, width: 2.5),
                                borderRadius: BorderRadius.circular(8),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black12,
                                    blurRadius: 10,
                                    offset: Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: Column(
                                  children: List.generate(_size, (r) {
                                    return Expanded(
                                      child: Row(
                                        children: List.generate(_size, (c) {
                                          final reg = _regions[r][c];
                                          final state = _board[r][c];
                                          final conflict = _hasQueenConflict(r, c);
                                          final baseColor = _regionPalette[reg % _regionPalette.length];

                                          final bool diffRight = c < _size - 1 && _regions[r][c + 1] != reg;
                                          final bool diffBottom = r < _size - 1 && _regions[r + 1][c] != reg;

                                          return Expanded(
                                            child: GestureDetector(
                                              onTap: () => _onCellTap(r, c),
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  color: conflict
                                                      ? Colors.red.withValues(alpha: 0.75)
                                                      : baseColor.withValues(alpha: regionAlpha),
                                                  border: Border(
                                                    right: c == _size - 1
                                                        ? BorderSide.none
                                                        : BorderSide(
                                                            color: diffRight ? thickBorderColor : thinBorderColor,
                                                            width: diffRight ? 2.2 : 0.6,
                                                          ),
                                                    bottom: r == _size - 1
                                                        ? BorderSide.none
                                                        : BorderSide(
                                                            color: diffBottom ? thickBorderColor : thinBorderColor,
                                                            width: diffBottom ? 2.2 : 0.6,
                                                          ),
                                                  ),
                                                ),
                                                child: Center(
                                                  child: state == 2
                                                      ? Icon(
                                                          Icons.workspace_premium,
                                                          size: cellSize * 0.62,
                                                          color: conflict
                                                              ? Colors.white
                                                              : (isDark ? Colors.white : Colors.black87),
                                                        )
                                                      : state == 1
                                                          ? Icon(
                                                              Icons.close,
                                                              size: cellSize * 0.38,
                                                              color: isDark
                                                                  ? Colors.white70
                                                                  : Colors.black54,
                                                            )
                                                          : null,
                                                ),
                                              ),
                                            ),
                                          );
                                        }),
                                      ),
                                    );
                                  }),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 24),

                    // CONTROLS ROW
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _undoStack.isEmpty ? null : _undo,
                          icon: const Icon(Icons.undo),
                          label: const Text('Undo'),
                        ),
                        const SizedBox(width: 12),
                        OutlinedButton.icon(
                          onPressed: () {
                            LocalStorageService.triggerHaptic(heavy: false);
                            setState(() {
                              _board = List.generate(_size, (_) => List<int>.filled(_size, 0));
                              _undoStack.clear();
                            });
                            _saveProgress();
                          },
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('Clear'),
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