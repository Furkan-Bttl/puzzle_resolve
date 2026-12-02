import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../services/score_service.dart';

class NonogramScreen extends StatefulWidget {
  final String difficulty;

  const NonogramScreen({super.key, this.difficulty = 'Easy'});

  @override
  State<NonogramScreen> createState() => _NonogramScreenState();
}

class _NonogramScreenState extends State<NonogramScreen> {
  final _scoreService = ScoreService();

  late int _size;
  late List< List<int> > _board;
  late List< List<int> > _rowClues;
  late List< List<int> > _colClues;

  bool _isFillMode = true;
  bool _isCompleted = false;
  int? _dragTargetState;

  Timer? _timer;
  int _elapsedSeconds = 0;

  int get _basePoints {
    if (widget.difficulty == 'Easy') return 50;
    if (widget.difficulty == 'Hard') return 150;
    return 100;
  }

  int get _targetSeconds {
    if (widget.difficulty == 'Easy') return 60;  // 1 min (5x5)
    if (widget.difficulty == 'Hard') return 360; // 6 min (10x10)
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
    _size = widget.difficulty == 'Easy'
        ? 5
        : (widget.difficulty == 'Hard' ? 10 : 7);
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
            Text('Nonogram Guide'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Scoring & Speed Bonus', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text('• Current Difficulty: ${widget.difficulty} (${_size}x$_size, +$_basePoints Base RP)'),
            Text('• Target Time: ${_formatTime(_targetSeconds)}'),
            const Text('• Finish under target time to earn +10% up to +75% Speed Bonus RP.'),
            const Text('• No time penalty if you go over!'),
            const Divider(height: 20),
            const Text('Controls & Helpers', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            const Text('• Drag across cells to quickly fill or mark X.'),
            const Text('• Tap any GREEN (completed) row or column clue to auto-fill remaining empty cells with X.'),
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

  int _countSolutions5x5(List< List<int> > rowClues, List< List<int> > colClues) {
    final allLines = List.generate(1 << 5, (mask) {
      return List.generate(5, (i) => (mask & (1 << i)) != 0);
    });

    final validRows = List.generate(5, (r) {
      return allLines
          .where((line) => _listEquals(_computeClues(line), rowClues[r]))
          .toList();
    });

    int solutions = 0;
    final currentGrid = List< List<bool> >.filled(5, const []);

    void backtrack(int r) {
      if (solutions > 1) return;
      if (r == 5) {
        for (int c = 0; c < 5; c++) {
          final colLine = List.generate(5, (row) => currentGrid[row][c]);
          if (!_listEquals(_computeClues(colLine), colClues[c])) return;
        }
        solutions++;
        return;
      }

      for (final row in validRows[r]) {
        currentGrid[r] = row;
        backtrack(r + 1);
        if (solutions > 1) return;
      }
    }

    backtrack(0);
    return solutions;
  }

  void _generateNewGame() {
    final rand = Random();
    final totalCells = _size * _size;

    while (true) {
      int filledCount = 0;
      final solution = List.generate(_size, (_) {
        return List.generate(_size, (_) {
          final filled = rand.nextDouble() < 0.58;
          if (filled) filledCount++;
          return filled;
        });
      });

      if (filledCount < (totalCells * 0.42) || filledCount > (totalCells * 0.72)) {
        continue;
      }

      final rowClues = List.generate(_size, (r) => _computeClues(solution[r]));
      final colClues = List.generate(
        _size,
        (c) => _computeClues(List.generate(_size, (r) => solution[r][c])),
      );

      if (_size == 5 && _countSolutions5x5(rowClues, colClues) != 1) {
        continue;
      }

      _rowClues = rowClues;
      _colClues = colClues;
      break;
    }

    setState(() {
      _board = List.generate(_size, (_) => List.filled(_size, 0));
      _isCompleted = false;
      _dragTargetState = null;
    });
    _startTimer();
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

  void _fillRowWithX(int r) {
    if (_isCompleted || !_isRowSatisfied(r)) return;
    setState(() {
      for (int c = 0; c < _size; c++) {
        if (_board[r][c] == 0) _board[r][c] = 2;
      }
    });
  }

  void _fillColWithX(int c) {
    if (_isCompleted || !_isColSatisfied(c)) return;
    setState(() {
      for (int r = 0; r < _size; r++) {
        if (_board[r][c] == 0) _board[r][c] = 2;
      }
    });
  }

  void _handlePointer(Offset localPos, double cellSize, {required bool isStart}) {
    if (_isCompleted) return;

    final c = (localPos.dx / cellSize).floor();
    final r = (localPos.dy / cellSize).floor();
    if (r < 0 || r >= _size || c < 0 || c >= _size) return;

    if (isStart) {
      if (_isFillMode) {
        _dragTargetState = (_board[r][c] == 1) ? 0 : 1;
      } else {
        _dragTargetState = (_board[r][c] == 2) ? 0 : 2;
      }
    }

    if (_dragTargetState != null && _board[r][c] != _dragTargetState) {
      setState(() {
        _board[r][c] = _dragTargetState!;
      });
      _checkWin();
    }
  }

  Future<void> _checkWin() async {
    for (int i = 0; i < _size; i++) {
      if (!_isRowSatisfied(i) || !_isColSatisfied(i)) return;
    }

    _timer?.cancel();
    setState(() => _isCompleted = true);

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
            Text('Difficulty: ${widget.difficulty} (${_size}x$_size)'),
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
    final double clueSize = _size == 10 ? 54 : 58;
    final double clueFontSize = _size == 10 ? 11 : (_size == 7 ? 13 : 15);

    return Scaffold(
      appBar: AppBar(
        title: Text('Nonogram • ${_size}x$_size'),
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
                                          color: done ? Colors.greenAccent : Colors.white,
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

                    // ROW CLUES + DRAGGABLE GRID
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
                                      color: rowDone ? Colors.greenAccent : Colors.white,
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
                          onPanEnd: (_) => _dragTargetState = null,
                          onPanCancel: () => _dragTargetState = null,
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
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: state == 1
                                              ? Colors.deepPurpleAccent
                                              : Colors.white.withValues(alpha: 0.08),
                                          borderRadius: BorderRadius.circular(_size == 10 ? 3 : 6),
                                          border: Border.all(
                                            color: state == 1
                                                ? Colors.purpleAccent
                                                : Colors.white24,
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

                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(
                          value: true,
                          icon: Icon(Icons.square),
                          label: Text('Fill'),
                        ),
                        ButtonSegment(
                          value: false,
                          icon: Icon(Icons.close),
                          label: Text('Mark X'),
                        ),
                      ],
                      selected: {_isFillMode},
                      onSelectionChanged: (selection) {
                        setState(() => _isFillMode = selection.first);
                      },
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}