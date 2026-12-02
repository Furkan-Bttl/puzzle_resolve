import 'dart:math';
import 'package:flutter/material.dart';
import '../services/score_service.dart';

class NonogramScreen extends StatefulWidget {
  const NonogramScreen({super.key});

  @override
  State<NonogramScreen> createState() => _NonogramScreenState();
}

class _NonogramScreenState extends State<NonogramScreen> {
  static const int _size = 5;
  final _scoreService = ScoreService();

  // 0 = empty, 1 = filled, 2 = marked X
  late List< List<int> > _board;
  late List< List<int> > _rowClues;
  late List< List<int> > _colClues;

  bool _isFillMode = true;
  bool _isCompleted = false;
  int? _dragTargetState;

  @override
  void initState() {
    super.initState();
    _generateNewGame();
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

  // Counts solutions up to 2 to guarantee a strictly unique puzzle
  int _countSolutions(List< List<int> > rowClues, List< List<int> > colClues) {
    final allLines = List.generate(1 << _size, (mask) {
      return List.generate(_size, (i) => (mask & (1 << i)) != 0);
    });

    final validRows = List.generate(_size, (r) {
      return allLines
          .where((line) => _listEquals(_computeClues(line), rowClues[r]))
          .toList();
    });

    int solutions = 0;
    final currentGrid = List< List<bool> >.filled(_size, const []);

    void backtrack(int r) {
      if (solutions > 1) return;
      if (r == _size) {
        for (int c = 0; c < _size; c++) {
          final colLine = List.generate(_size, (row) => currentGrid[row][c]);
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

    while (true) {
      int filledCount = 0;
      final solution = List.generate(_size, (_) {
        return List.generate(_size, (_) {
          final filled = rand.nextDouble() < 0.58;
          if (filled) filledCount++;
          return filled;
        });
      });

      if (filledCount < 10 || filledCount > 20) continue;

      final rowClues = List.generate(_size, (r) => _computeClues(solution[r]));
      final colClues = List.generate(
        _size,
        (c) => _computeClues(List.generate(_size, (r) => solution[r][c])),
      );

      if (_countSolutions(rowClues, colClues) == 1) {
        _rowClues = rowClues;
        _colClues = colClues;
        break;
      }
    }

    setState(() {
      _board = List.generate(_size, (_) => List.filled(_size, 0));
      _isCompleted = false;
      _dragTargetState = null;
    });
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

    setState(() => _isCompleted = true);

    const earnedPoints = 100;
    final saved = await _scoreService.addResolvePoints('Nonogram', earnedPoints);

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
              ? 'Great logic! You earned +$earnedPoints ReSolve Points (RP) for Nonogram.'
              : 'Great logic! Sign in from the Profile tab to save your +$earnedPoints RP.',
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
    const double clueSize = 68;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nonogram (5x5)'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'New Game',
            onPressed: _generateNewGame,
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final gridWidth = constraints.maxWidth - clueSize;
                final cellSize = gridWidth / _size;

                return Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // COLUMN CLUES (Tap when green to fill remaining cells with X)
                    Row(
                      children: [
                        const SizedBox(width: clueSize),
                        ...List.generate(_size, (c) {
                          final done = _isColSatisfied(c);
                          return GestureDetector(
                            onTap: () => _fillColWithX(c),
                            child: Container(
                              width: cellSize,
                              height: clueSize,
                              alignment: Alignment.bottomCenter,
                              padding: const EdgeInsets.only(bottom: 6),
                              color: Colors.transparent,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: _colClues[c]
                                    .map(
                                      (n) => Text(
                                        '$n',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.bold,
                                          color: done
                                              ? Colors.greenAccent
                                              : Colors.white,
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

                    // ROW CLUES + DRAGGABLE 5x5 GRID
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Row clues column
                        Column(
                          children: List.generate(_size, (r) {
                            final rowDone = _isRowSatisfied(r);
                            return GestureDetector(
                              onTap: () => _fillRowWithX(r),
                              child: Container(
                                width: clueSize,
                                height: cellSize,
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.only(right: 10),
                                color: Colors.transparent,
                                child: Text(
                                  _rowClues[r].join('  '),
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: rowDone
                                        ? Colors.greenAccent
                                        : Colors.white,
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),

                        // Draggable 5x5 grid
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
                                    return Container(
                                      width: cellSize,
                                      height: cellSize,
                                      padding: const EdgeInsets.all(2),
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: state == 1
                                              ? Colors.deepPurpleAccent
                                              : Colors.white.withValues(alpha: 0.08),
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(
                                            color: state == 1
                                                ? Colors.purpleAccent
                                                : Colors.white24,
                                          ),
                                        ),
                                        child: state == 2
                                            ? const Center(
                                                child: Icon(
                                                  Icons.close,
                                                  color: Colors.redAccent,
                                                  size: 24,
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

                    const SizedBox(height: 28),

                    // FILL / MARK X MODE TOGGLE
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
                    const SizedBox(height: 10),
                    const Text(
                      'Tip: Drag to paint cells. Tap a green clue to mark empty cells with X.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey, fontSize: 12),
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