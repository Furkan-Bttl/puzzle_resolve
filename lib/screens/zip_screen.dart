import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../services/score_service.dart';
import '../services/local_storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/puzzle_background.dart';

class ZipScreen extends StatefulWidget {
  final String difficulty;
  final bool resumeSaved;

  const ZipScreen({
    super.key,
    this.difficulty = 'Easy',
    this.resumeSaved = false,
  });

  @override
  State<ZipScreen> createState() => _ZipScreenState();
}

class _ZipScreenState extends State<ZipScreen> {
  final _scoreService = ScoreService();

  late String _currentDifficulty;
  late int _size;
  // cellIndex (r * _size + c) -> checkpoint number (1.._totalCheckpoints)
  late Map<int, int> _checkpoints;
  late int _totalCheckpoints;
  // Set of wall keys "minIdx-maxIdx" between orthogonally adjacent cells
  late Set<String> _walls;
  // Current user path as list of cell indices (r * _size + c)
  List<int> _userPath = [];

  bool _isCompleted = false;
  bool _isLoading = true;
  int? _lastDragCell;
  final Map<int, double> _cpScale = {};

  Timer? _timer;
  int _elapsedSeconds = 0;

  int _sizeForDifficulty(String diff) {
    if (diff == 'Easy') return 5;
    if (diff == 'Hard') return 7;
    return 6; // Medium
  }

  int get _basePoints {
    if (_currentDifficulty == 'Easy') return 50;
    if (_currentDifficulty == 'Hard') return 150;
    return 100;
  }

  int get _targetSeconds {
    if (_currentDifficulty == 'Easy') return 60;
    if (_currentDifficulty == 'Hard') return 210;
    return 120;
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
      final saved = await LocalStorageService.loadGame('zip');
      if (saved != null && mounted) {
        try {
          _currentDifficulty = (saved['difficulty'] as String?) ?? widget.difficulty;
          _size = (saved['size'] as int?) ?? _sizeForDifficulty(_currentDifficulty);
          _elapsedSeconds = (saved['elapsedSeconds'] as int?) ?? 0;
          _totalCheckpoints = (saved['totalCheckpoints'] as int?) ?? 6;
          final rawCp = Map<String, dynamic>.from(saved['checkpoints'] as Map);
          _checkpoints = rawCp.map((k, v) => MapEntry(int.parse(k), (v as num).toInt()));
          _walls = Set<String>.from(saved['walls'] as List);
          _userPath = List<int>.from(saved['userPath'] as List);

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
    await LocalStorageService.saveGame('zip', {
      'difficulty': _currentDifficulty,
      'size': _size,
      'elapsedSeconds': _elapsedSeconds,
      'totalCheckpoints': _totalCheckpoints,
      'checkpoints': _checkpoints.map((k, v) => MapEntry(k.toString(), v)),
      'walls': _walls.toList(),
      'userPath': _userPath,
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

  String _wallKey(int a, int b) => a < b ? '$a-$b' : '$b-$a';

  bool _isAdjacent(int a, int b) {
    final ra = a ~/ _size, ca = a % _size;
    final rb = b ~/ _size, cb = b % _size;
    return (ra - rb).abs() + (ca - cb).abs() == 1;
  }

  bool _hasWallBetween(int a, int b) => _walls.contains(_wallKey(a, b));

  // --- GENERATOR: HAMILTONIAN PATH (WARNSDORFF + BACKTRACKING) ---
  List<int> _generateHamiltonianPath(int n, Random rand) {
    final total = n * n;
    const dirs = [
      [-1, 0],
      [1, 0],
      [0, -1],
      [0, 1],
    ];

    List<int> getNeighbors(int idx, List<bool> visited) {
      final r = idx ~/ n, c = idx % n;
      final res = <int>[];
      for (final d in dirs) {
        final nr = r + d[0], nc = c + d[1];
        if (nr >= 0 && nr < n && nc >= 0 && nc < n) {
          final nIdx = nr * n + nc;
          if (!visited[nIdx]) res.add(nIdx);
        }
      }
      return res;
    }

    for (int attempt = 0; attempt < 40; attempt++) {
      final start = rand.nextInt(total);
      final visited = List<bool>.filled(total, false);
      final path = <int>[start];
      visited[start] = true;
      int steps = 0;

      bool dfs(int curr) {
        if (path.length == total) return true;
        if (++steps > 4000) return false;

        final neighbors = getNeighbors(curr, visited);
        if (neighbors.isEmpty) return false;

        // Warnsdorff heuristic: visit cells with fewest onward moves first
        neighbors.shuffle(rand);
        neighbors.sort((a, b) =>
            getNeighbors(a, visited).length.compareTo(getNeighbors(b, visited).length));

        for (final next in neighbors) {
          visited[next] = true;
          path.add(next);
          if (dfs(next)) return true;
          path.removeLast();
          visited[next] = false;
        }
        return false;
      }

      if (dfs(start)) return path;
    }

    // Fallback snake path (always valid)
    final snake = <int>[];
    for (int r = 0; r < n; r++) {
      for (int c = 0; c < n; c++) {
        snake.add(r * n + (r.isEven ? c : (n - 1 - c)));
      }
    }
    return snake;
  }

  void _generateNewGame() {
    final rand = Random();
    final total = _size * _size;
    final path = _generateHamiltonianPath(_size, rand);

    // Pick checkpoints along the path
    _totalCheckpoints = _size == 5 ? 6 : (_size == 6 ? 7 : 8);
    final checkpoints = <int, int>{};
    checkpoints[path.first] = 1;
    checkpoints[path.last] = _totalCheckpoints;

    final step = (total - 1) / (_totalCheckpoints - 1);
    for (int k = 2; k < _totalCheckpoints; k++) {
      int idx = (step * (k - 1)).round();
      // Slight jitter for organic feel
      final jitter = rand.nextInt(3) - 1;
      idx = (idx + jitter).clamp(1, total - 2);
      while (checkpoints.containsKey(path[idx])) {
        idx = (idx + 1).clamp(1, total - 2);
      }
      checkpoints[path[idx]] = k;
    }

    // Collect non-path edges to place a few strategic walls
    final pathEdges = <String>{};
    for (int i = 0; i < path.length - 1; i++) {
      pathEdges.add(_wallKey(path[i], path[i + 1]));
    }

    final candidateWalls = <String>[];
    for (int r = 0; r < _size; r++) {
      for (int c = 0; c < _size; c++) {
        final idx = r * _size + c;
        if (c + 1 < _size) {
          final k = _wallKey(idx, idx + 1);
          if (!pathEdges.contains(k)) candidateWalls.add(k);
        }
        if (r + 1 < _size) {
          final k = _wallKey(idx, idx + _size);
          if (!pathEdges.contains(k)) candidateWalls.add(k);
        }
      }
    }
    candidateWalls.shuffle(rand);
    final wallCount = _size == 5 ? 2 : (_size == 6 ? 4 : 6);
    final walls = candidateWalls.take(wallCount).toSet();

    setState(() {
      _checkpoints = checkpoints;
      _walls = walls;
      _userPath = [path.first]; // Start automatically at checkpoint 1
      _isCompleted = false;
      _isLoading = false;
      _lastDragCell = null;
    });
    _startTimer(resetTime: true);
    _saveProgress();
  }

  // --- PATH LOGIC ---
  int _highestCheckpointVisited() {
    int highest = 0;
    for (final cell in _userPath) {
      final cp = _checkpoints[cell];
      if (cp != null && cp > highest) highest = cp;
    }
    return highest;
  }

  bool _canStepInto(int nextCell) {
    if (_userPath.isEmpty) return _checkpoints[nextCell] == 1;
    final head = _userPath.last;
    if (!_isAdjacent(head, nextCell)) return false;
    if (_hasWallBetween(head, nextCell)) return false;
    if (_userPath.contains(nextCell)) return false;

    // Enforce ascending checkpoint order
    final cp = _checkpoints[nextCell];
    if (cp != null) {
      final expectedNext = _highestCheckpointVisited() + 1;
      if (cp != expectedNext) return false;
    }
    return true;
  }

  void _triggerCheckpointPop(int cellIdx) {
    setState(() => _cpScale[cellIdx] = 1.32);
    Future.delayed(const Duration(milliseconds: 180), () {
      if (mounted) {
        setState(() => _cpScale[cellIdx] = 1.0);
      }
    });
  }

  void _handleCellInteraction(int cellIdx, {required bool isStart}) {
    if (_isCompleted) return;
    if (!isStart && cellIdx == _lastDragCell) return;
    _lastDragCell = cellIdx;

    final existingIdx = _userPath.indexOf(cellIdx);
    if (existingIdx != -1) {
      // Tap (isStart): rewind to any tapped cell in path
      // Drag (!isStart): ONLY allow stepping back 1 cell (prevents accidental jumps)
      final bool allowRewind = isStart
          ? existingIdx < _userPath.length - 1
          : existingIdx == _userPath.length - 2;

      if (allowRewind) {
        LocalStorageService.triggerHaptic(heavy: false);
        setState(() {
          _userPath = _userPath.sublist(0, existingIdx + 1);
        });
        _saveProgress();
      }
      return;
    }

    // Try stepping forward
    if (_canStepInto(cellIdx)) {
      final isCp = _checkpoints.containsKey(cellIdx);
      LocalStorageService.triggerHaptic(heavy: isCp);
      setState(() {
        _userPath.add(cellIdx);
      });
      if (isCp) _triggerCheckpointPop(cellIdx);

      if (_userPath.length == _size * _size &&
          _checkpoints[_userPath.last] == _totalCheckpoints) {
        _handleWin();
      } else {
        _saveProgress();
      }
    }
  }

  void _handlePointer(Offset localPos, double cellSize, {required bool isStart}) {
    final c = (localPos.dx / cellSize).floor();
    final r = (localPos.dy / cellSize).floor();
    if (r < 0 || r >= _size || c < 0 || c >= _size) return;
    _handleCellInteraction(r * _size + c, isStart: isStart);
  }

  Future<void> _handleWin() async {
    _timer?.cancel();
    setState(() => _isCompleted = true);
    await LocalStorageService.clearGame('zip');
    LocalStorageService.triggerHaptic(heavy: true);

    final double bonusRate = _calculateSpeedBonusRate();
    final int bonusPercent = (bonusRate * 100).round();
    final int speedBonus = (_basePoints * bonusRate).round();
    final int totalPoints = _basePoints + speedBonus;

    final saved = await _scoreService.addResolvePoints('Zip', totalPoints);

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
            Expanded(child: Text('How to Play Zip')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Rules', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            const Text('• Draw a single continuous path from 1 to the last number in order.'),
            const Text('• You must visit every single cell on the board.'),
            const Text('• You cannot cross your own path or pass through thick walls.'),
            const Divider(height: 20),
            const Text('Controls', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            const Text('• Drag from the head of your path to extend it.'),
            const Text('• Drag backwards or tap any visited cell to rewind.'),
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
    final boardBg = isDark ? AppTheme.darkSurface : Colors.white.withValues(alpha: 0.94);
    final thinBorder = isDark ? Colors.white12 : Colors.black12;
    final wallColor = isDark ? Colors.white : Colors.black87;
    final pathColor = Theme.of(context).colorScheme.primary;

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
                  'Zip',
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
                    // Progress pill
                    Text(
                      '${_userPath.length} / ${_size * _size} cells filled',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isDark ? Colors.white70 : AppTheme.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // BOARD
                    AspectRatio(
                      aspectRatio: 1,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final cellSize = constraints.maxWidth / _size;
                          return GestureDetector(
                            onPanDown: (d) {
                                _lastDragCell = null;
                                _handlePointer(d.localPosition, cellSize, isStart: true);
                              },
                              onPanUpdate: (d) =>
                                  _handlePointer(d.localPosition, cellSize, isStart: false),
                            onPanEnd: (_) => _lastDragCell = null,
                            onPanCancel: () => _lastDragCell = null,
                            child: Container(
                              decoration: BoxDecoration(
                                color: boardBg,
                                border: Border.all(color: wallColor, width: 2.5),
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black12,
                                    blurRadius: 10,
                                    offset: Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: Stack(
                                  children: [
                                    // 1. GRID CELLS & WALLS
                                    Column(
                                      children: List.generate(_size, (r) {
                                        return Expanded(
                                          child: Row(
                                            children: List.generate(_size, (c) {
                                              final idx = r * _size + c;
                                              final wallRight = c + 1 < _size &&
                                                  _hasWallBetween(idx, idx + 1);
                                              final wallBottom = r + 1 < _size &&
                                                  _hasWallBetween(idx, idx + _size);
                                              final inPath = _userPath.contains(idx);

                                              return Expanded(
                                                child: Container(
                                                  decoration: BoxDecoration(
                                                    color: inPath
                                                        ? pathColor.withValues(alpha: 0.14)
                                                        : Colors.transparent,
                                                    border: Border(
                                                      right: c == _size - 1
                                                          ? BorderSide.none
                                                          : BorderSide(
                                                              color: wallRight ? wallColor : thinBorder,
                                                              width: wallRight ? 3.5 : 0.8,
                                                            ),
                                                      bottom: r == _size - 1
                                                          ? BorderSide.none
                                                          : BorderSide(
                                                              color: wallBottom ? wallColor : thinBorder,
                                                              width: wallBottom ? 3.5 : 0.8,
                                                            ),
                                                    ),
                                                  ),
                                                ),
                                              );
                                            }),
                                          ),
                                        );
                                      }),
                                    ),

                                    // 2. CONTINUOUS PATH LINE
                                    IgnorePointer(
                                      child: CustomPaint(
                                        size: Size(constraints.maxWidth, constraints.maxWidth),
                                        painter: _ZipPathPainter(
                                          path: _userPath,
                                          size: _size,
                                          cellSize: cellSize,
                                          color: pathColor,
                                        ),
                                      ),
                                    ),

                                    // 3. CHECKPOINT NUMBERS
                                    IgnorePointer(
                                      child: Column(
                                        children: List.generate(_size, (r) {
                                          final nextTargetCp = _highestCheckpointVisited() + 1;
                                          return Expanded(
                                            child: Row(
                                              children: List.generate(_size, (c) {
                                                final idx = r * _size + c;
                                                final cp = _checkpoints[idx];
                                                if (cp == null) {
                                                  return const Expanded(child: SizedBox());
                                                }
                                                final isVisited = _userPath.contains(idx);
                                                final isNextTarget = !isVisited && cp == nextTargetCp;
                                                final scale = _cpScale[idx] ?? 1.0;

                                                return Expanded(
                                                  child: Center(
                                                    child: AnimatedScale(
                                                      scale: scale,
                                                      duration: const Duration(milliseconds: 180),
                                                      curve: Curves.easeOutBack,
                                                      child: AnimatedContainer(
                                                        duration: const Duration(milliseconds: 220),
                                                        width: cellSize * (isNextTarget ? 0.62 : 0.56),
                                                        height: cellSize * (isNextTarget ? 0.62 : 0.56),
                                                        decoration: BoxDecoration(
                                                          shape: BoxShape.circle,
                                                          color: isVisited
                                                              ? pathColor
                                                              : isNextTarget
                                                                  ? const Color(0xFFD97706)
                                                                  : (isDark ? Colors.grey.shade800 : Colors.black87),
                                                          border: Border.all(
                                                            color: isNextTarget ? Colors.amberAccent : Colors.white,
                                                            width: isNextTarget ? 2.5 : 2,
                                                          ),
                                                          boxShadow: isNextTarget
                                                              ? [
                                                                  BoxShadow(
                                                                    color: Colors.amber.withValues(alpha: 0.55),
                                                                    blurRadius: 8,
                                                                    spreadRadius: 1,
                                                                  ),
                                                                ]
                                                              : null,
                                                        ),
                                                        alignment: Alignment.center,
                                                        child: Text(
                                                          '$cp',
                                                          style: TextStyle(
                                                            color: Colors.white,
                                                            fontWeight: FontWeight.bold,
                                                            fontSize: cellSize * 0.28,
                                                          ),
                                                        ),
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
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 24),

                    // CONTROLS
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _userPath.length <= 1
                              ? null
                              : () {
                                  LocalStorageService.triggerHaptic(heavy: false);
                                  setState(() => _userPath.removeLast());
                                  _saveProgress();
                                },
                          icon: const Icon(Icons.undo),
                          label: const Text('Undo'),
                        ),
                        const SizedBox(width: 12),
                        OutlinedButton.icon(
                          onPressed: _userPath.length <= 1
                              ? null
                              : () {
                                  LocalStorageService.triggerHaptic(heavy: false);
                                  setState(() => _userPath = [_userPath.first]);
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

class _ZipPathPainter extends CustomPainter {
  final List<int> path;
  final int size;
  final double cellSize;
  final Color color;

  _ZipPathPainter({
    required this.path,
    required this.size,
    required this.cellSize,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size canvasSize) {
    if (path.isEmpty) return;

    final paint = Paint()
      ..color = color.withValues(alpha: 0.72)
      ..strokeWidth = cellSize * 0.36
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    Offset centerOf(int idx) {
      final r = idx ~/ size;
      final c = idx % size;
      return Offset((c + 0.5) * cellSize, (r + 0.5) * cellSize);
    }

    if (path.length == 1) {
      canvas.drawCircle(
        centerOf(path.first),
        cellSize * 0.18,
        Paint()..color = color.withValues(alpha: 0.72),
      );
      return;
    }

    final drawPath = Path();
    final first = centerOf(path.first);
    drawPath.moveTo(first.dx, first.dy);
    for (int i = 1; i < path.length; i++) {
      final pt = centerOf(path[i]);
      drawPath.lineTo(pt.dx, pt.dy);
    }
    canvas.drawPath(drawPath, paint);
  }

  @override
  bool shouldRepaint(covariant _ZipPathPainter oldDelegate) => true;
}