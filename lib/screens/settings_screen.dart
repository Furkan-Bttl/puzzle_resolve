import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/auth_service.dart';
import '../services/local_storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/puzzle_background.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _haptics = true;
  bool _sound = true;
  bool _nonogramAutoX = true;
  bool _darkMode = false;
  bool _sudokuAssist = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final h = await LocalStorageService.getHapticsEnabled();
    final s = await LocalStorageService.getSoundEnabled();
    final ax = await LocalStorageService.getNonogramAutoX();
    final dm = await LocalStorageService.getDarkModeEnabled();
    final sudokuAssist = await LocalStorageService.getSudokuAssistEnabled();

    if (mounted) {
      setState(() {
        _haptics = h;
        _sound = s;
        _nonogramAutoX = ax;
        _darkMode = dm;
        _sudokuAssist = sudokuAssist;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return PuzzleBackground(
      child: Scaffold(
        appBar: AppBar(title: const Text('Settings')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('Gameplay & Feedback', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  SwitchListTile(
                    secondary: Icon(
                      _darkMode ? Icons.dark_mode : Icons.light_mode,
                      color: AppTheme.primaryPurple,
                    ),
                    title: const Text('Dark Mode'),
                    subtitle: const Text('Switch between light paper and dark theme'),
                    value: _darkMode,
                    onChanged: (val) async {
                      setState(() => _darkMode = val);
                      await LocalStorageService.setDarkModeEnabled(val);
                    },
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: const Icon(Icons.vibration, color: AppTheme.primaryPurple),
                    title: const Text('Vibration (Haptic Feedback)'),
                    subtitle: const Text('Vibrate on moves and completions'),
                    value: _haptics,
                    onChanged: (val) async {
                      setState(() => _haptics = val);
                      await LocalStorageService.setHapticsEnabled(val);
                    },
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: const Icon(Icons.volume_up_outlined, color: AppTheme.primaryPurple),
                    title: const Text('Sound Effects'),
                    subtitle: const Text('Play subtle audio cues (coming soon)'),
                    value: _sound,
                    onChanged: (val) async {
                      setState(() => _sound = val);
                      await LocalStorageService.setSoundEnabled(val);
                    },
                  ),
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
                    child: Text(
                      'PUZZLE ASSISTS',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.1,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                  Card(
                    child: Column(
                      children: [
                        SwitchListTile(
                          secondary: const Icon(Icons.grid_on),
                          title: const Text('Nonogram • Auto-X'),
                          subtitle: const Text(
                            'Automatically marks remaining cells with X when a row or column is completed.',
                          ),
                          value: _nonogramAutoX,
                          onChanged: (val) async {
                            setState(() => _nonogramAutoX = val);
                            await LocalStorageService.setNonogramAutoX(val);
                          },
                        ),
                        const Divider(height: 1),
                        SwitchListTile(
                          secondary: const Icon(Icons.apps),
                          title: const Text('Sudoku • Highlight Same Numbers'),
                          subtitle: const Text(
                            'Highlights matching digits across the board when you select a cell.',
                          ),
                          value: _sudokuAssist,
                          onChanged: (val) async {
                            setState(() => _sudokuAssist = val);
                            await LocalStorageService.setSudokuAssistEnabled(val);
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            const Text('Tutorials & Tactics', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Card(
              child: Column(
                children: [
                  ExpansionTile(
                    leading: Icon(Icons.menu_book_outlined, color: AppTheme.primaryPurple),
                    title: Text('How Puzzle ReSolve Works', style: TextStyle(fontWeight: FontWeight.w600)),
                    childrenPadding: EdgeInsets.fromLTRB(16, 0, 16, 14),
                    children: [
                      Text(
                        'Solve puzzles to earn ReSolve Points (RP) for each game. Finish under the target time to earn up to +75% Speed Bonus RP—no penalties if you take your time!',
                      ),
                    ],
                  ),
                  Divider(height: 1),
                  ExpansionTile(
                    leading: Icon(Icons.grid_on, color: AppTheme.accentTurquoise),
                    title: Text('Sudoku Tactics', style: TextStyle(fontWeight: FontWeight.w600)),
                    childrenPadding: EdgeInsets.fromLTRB(16, 0, 16, 14),
                    children: [
                      Text(
                        '• Cross-Hatching: Scan rows and columns simultaneously to find the only valid cell for a digit in a 3x3 box.\n'
                        '• Notes Mode: Mark candidates in tricky cells to spot Naked Pairs.',
                      ),
                    ],
                  ),
                  Divider(height: 1),
                  ExpansionTile(
                    leading: Icon(Icons.grid_4x4, color: AppTheme.accentTurquoise),
                    title: Text('Nonogram Tactics', style: TextStyle(fontWeight: FontWeight.w600)),
                    childrenPadding: EdgeInsets.fromLTRB(16, 0, 16, 14),
                    children: [
                      Text(
                        '• Overlap Rule: On a 10x10 board, a clue of "6" guarantees the middle 2 cells are always filled regardless of alignment.\n'
                        '• Mark X: Always mark impossible cells with X to narrow down the remaining space.',
                      ),
                    ],
                  ),
                ],
              ),
            ),

            if (user != null) ...[
              const SizedBox(height: 20),
              const Text('Account', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.lock_reset, color: Colors.amber),
                      title: const Text('Reset Password'),
                      subtitle: Text('Send reset link to ${user.email ?? 'your email'}'),
                      onTap: () async {
                        if (user.email != null) {
                          await FirebaseAuth.instance.sendPasswordResetEmail(email: user.email!);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Password reset email sent!')),
                            );
                          }
                        }
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.logout, color: Colors.redAccent),
                      title: const Text('Sign Out', style: TextStyle(color: Colors.redAccent)),
                      onTap: () async {
                        await AuthService().signOut();
                        if (context.mounted) Navigator.pop(context);
                      },
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}