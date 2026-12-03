import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../theme/app_theme.dart';
import '../utils/streak_helper.dart';
import '../widgets/puzzle_background.dart';
import 'auth_screen.dart';
import 'settings_screen.dart';

class ProfileScreen extends StatelessWidget {
  final String? viewedUserId;

  const ProfileScreen({super.key, this.viewedUserId});

  bool get _isOwnProfile => viewedUserId == null;

  void _showAddFriendDialog(BuildContext context, String currentUid) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Friend'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: 'Username',
            hintText: 'Enter exact username',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.person_search),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final targetName = controller.text.trim();
              if (targetName.isEmpty) return;

              final query = await FirebaseFirestore.instance
                  .collection('users')
                  .where('username', isEqualTo: targetName)
                  .limit(1)
                  .get();

              if (!context.mounted) return;
              Navigator.pop(ctx);

              if (query.docs.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('User "$targetName" not found.')),
                );
                return;
              }

              final friendUid = query.docs.first.id;
              if (friendUid == currentUid) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("You can't add yourself as a friend.")),
                );
                return;
              }

              await FirebaseFirestore.instance.collection('users').doc(currentUid).set({
                'friends': FieldValue.arrayUnion([friendUid]),
              }, SetOptions(merge: true));

              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Added $targetName to your friends!')),
                );
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  Widget _buildPodiumSlot({
    required bool isDark,
    required int rank,
    required MapEntry<String, int>? entry,
    required double height,
    required Color medalColor,
  }) {
    final activeTextColor = isDark ? Colors.white : AppTheme.inkDark;
    final emptyTextColor = isDark ? Colors.white38 : Colors.black38;

    return Expanded(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text(
            entry?.key ?? '—',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: entry != null ? activeTextColor : emptyTextColor,
            ),
          ),
          const SizedBox(height: 4),
          Container(
            height: height,
            width: double.infinity,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: entry != null
                  ? medalColor.withValues(alpha: 0.18)
                  : (isDark
                      ? Colors.white.withValues(alpha: 0.04)
                      : Colors.black.withValues(alpha: 0.05)),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
              border: Border.all(
                color: entry != null
                    ? medalColor.withValues(alpha: 0.65)
                    : (isDark ? Colors.white12 : Colors.black12),
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  entry != null ? Icons.emoji_events : Icons.lock_outline,
                  color: entry != null
                      ? medalColor
                      : (isDark ? Colors.white24 : Colors.black38),
                  size: rank == 1 ? 28 : 22,
                ),
                const SizedBox(height: 4),
                Text(
                  entry != null ? StreakHelper.formatCompact(entry.value) : '0',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: entry != null ? activeTextColor : emptyTextColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final rpTextColor = isDark ? Colors.amberAccent : const Color(0xFFD97706);

    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, authSnapshot) {
        if (authSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (_isOwnProfile && !authSnapshot.hasData) {
          return const AuthScreen();
        }

        final currentUser = authSnapshot.data;
        final targetUid = viewedUserId ?? currentUser!.uid;

        return StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance.collection('users').doc(targetUid).snapshots(),
          builder: (context, docSnapshot) {
            if (!docSnapshot.hasData) {
              return const Scaffold(body: Center(child: CircularProgressIndicator()));
            }

            final data = docSnapshot.data!.data() as Map<String, dynamic>? ?? {};
            final username = data['username'] ?? 'Player';
            final streak = (data['dailyStreak'] ?? 0) as int;
            final rawPoints = Map<String, dynamic>.from(data['resolvePoints'] ?? {});
            final resolvePoints = rawPoints.map((k, v) => MapEntry(k, (v as num).toInt()));
            final friends = List<String>.from(data['friends'] ?? []);

            final totalRP = resolvePoints.values.fold<int>(0, (sum, v) => sum + v);
            final title = StreakHelper.getCurrentTitle(streak);

            final sortedPuzzles = resolvePoints.entries.toList()
              ..sort((a, b) => b.value.compareTo(a.value));

            final scaffold = Scaffold(
              appBar: AppBar(
                title: Text(_isOwnProfile ? 'Profile' : username),
                actions: [
                  if (_isOwnProfile)
                    IconButton(
                      icon: const Icon(Icons.settings),
                      tooltip: 'Settings',
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const SettingsScreen()),
                      ),
                    ),
                ],
              ),
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // ROW 1: AVATAR + USERNAME + TITLE + STREAK & TOTAL RP PILLS
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 34,
                        backgroundColor: AppTheme.primaryPurple.withValues(alpha: 0.2),
                        child: Text(
                          username.isNotEmpty ? username[0].toUpperCase() : 'P',
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryPurple,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    username,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: title.color.withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: title.color.withValues(alpha: 0.5)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(title.icon, size: 13, color: title.color),
                                      const SizedBox(width: 4),
                                      Text(
                                        title.name,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: title.color,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: Colors.orange.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: Colors.orange.withValues(alpha: 0.45)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.local_fire_department, size: 15, color: Colors.orange),
                                      const SizedBox(width: 4),
                                      Text(
                                        '$streak Day Streak',
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: Colors.amber.withValues(alpha: 0.20),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: const Color(0xFFD97706).withValues(alpha: 0.45),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.star, size: 15, color: Color(0xFFD97706)),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${StreakHelper.formatCompact(totalRP)} Total RP',
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // ROW 2: TOP 3 PODIUM
                  Container(
                    padding: const EdgeInsets.fromLTRB(12, 14, 12, 0),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppTheme.darkSurface.withValues(alpha: 0.92)
                          : Colors.white.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
                    ),
                    child: SizedBox(
                      height: 118,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          _buildPodiumSlot(
                            isDark: isDark,
                            rank: 2,
                            entry: sortedPuzzles.length > 1 ? sortedPuzzles[1] : null,
                            height: 76,
                            medalColor: Colors.blueGrey.shade400,
                          ),
                          _buildPodiumSlot(
                            isDark: isDark,
                            rank: 1,
                            entry: sortedPuzzles.isNotEmpty ? sortedPuzzles[0] : null,
                            height: 94,
                            medalColor: const Color(0xFFD97706),
                          ),
                          _buildPodiumSlot(
                            isDark: isDark,
                            rank: 3,
                            entry: sortedPuzzles.length > 2 ? sortedPuzzles[2] : null,
                            height: 64,
                            medalColor: Colors.deepOrangeAccent,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // RESOLVE POINTS LIST
                  const Text('ReSolve Points', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  if (sortedPuzzles.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: Text(
                          'No puzzles solved yet. Play your first puzzle to start earning ReSolve Points!',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey),
                        ),
                      ),
                    )
                  else
                    Card(
                      child: Column(
                        children: sortedPuzzles.map((entry) {
                          return ListTile(
                            leading: const Icon(Icons.emoji_events, color: Color(0xFFD97706)),
                            title: Text(entry.key, style: const TextStyle(fontWeight: FontWeight.w600)),
                            trailing: Text(
                              '${entry.value} RP',
                              style: TextStyle(fontWeight: FontWeight.bold, color: rpTextColor),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  const SizedBox(height: 24),

                  // FRIENDS SECTION
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Friends', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      if (_isOwnProfile && currentUser != null)
                        TextButton.icon(
                          onPressed: () => _showAddFriendDialog(context, currentUser.uid),
                          icon: const Icon(Icons.person_add, size: 18),
                          label: const Text('Add'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (friends.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: Text(
                          'No friends added yet. Tap "+ Add" to connect with friends by username!',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey),
                        ),
                      ),
                    )
                  else
                    Card(
                      child: Column(
                        children: friends.map((friendUid) {
                          return StreamBuilder<DocumentSnapshot>(
                            stream: FirebaseFirestore.instance.collection('users').doc(friendUid).snapshots(),
                            builder: (context, fSnap) {
                              if (!fSnap.hasData) return const SizedBox.shrink();
                              final fData = fSnap.data!.data() as Map<String, dynamic>? ?? {};
                              final fName = fData['username'] ?? 'Player';
                              final fStreak = (fData['dailyStreak'] ?? 0) as int;
                              final fRawRP = Map<String, dynamic>.from(fData['resolvePoints'] ?? {});
                              final fTotalRP = fRawRP.values.fold<int>(0, (s, v) => s + (v as num).toInt());

                              return ListTile(
                                leading: CircleAvatar(
                                  radius: 18,
                                  child: Text(fName.isNotEmpty ? fName[0].toUpperCase() : 'P'),
                                ),
                                title: Text(fName, style: const TextStyle(fontWeight: FontWeight.w600)),
                                subtitle: Text('🔥 $fStreak day streak', style: const TextStyle(fontSize: 12)),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '${StreakHelper.formatCompact(fTotalRP)} RP',
                                      style: TextStyle(fontWeight: FontWeight.bold, color: rpTextColor),
                                    ),
                                    const SizedBox(width: 4),
                                    const Icon(Icons.chevron_right, color: Colors.grey),
                                  ],
                                ),
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => ProfileScreen(viewedUserId: friendUid),
                                    ),
                                  );
                                },
                              );
                            },
                          );
                        }).toList(),
                      ),
                    ),
                ],
              ),
            );

            return _isOwnProfile ? scaffold : PuzzleBackground(child: scaffold);
          },
        );
      },
    );
  }
}