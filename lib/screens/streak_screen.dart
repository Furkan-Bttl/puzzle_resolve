import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../theme/app_theme.dart';
import '../utils/streak_helper.dart';

class StreakScreen extends StatefulWidget {
  const StreakScreen({super.key});

  @override
  State<StreakScreen> createState() => _StreakScreenState();
}

class _StreakScreenState extends State<StreakScreen> {
  final PageController _titlePageController = PageController();
  int _titlePageIndex = 0;

  @override
  void dispose() {
    _titlePageController.dispose();
    super.dispose();
  }

  void _showFreezeInfo(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.ac_unit, color: Colors.lightBlueAccent),
            SizedBox(width: 8),
            Expanded(
              child: Text('How Streak Freeze Works'),
            ),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('• If you miss a day, a Streak Freeze automatically protects your daily streak.'),
            SizedBox(height: 8),
            Text('• Earn +1 Streak Freeze every time you complete a Perfect Week (7 days in a row).'),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  Widget _buildTitlesCarousel(BuildContext context, int streak) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const int itemsPerPage = 4;
    final allTitles = StreakHelper.titles;
    final int pageCount = (allTitles.length / itemsPerPage).ceil();

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
        child: Column(
          children: [
            SizedBox(
              height: 92,
              child: PageView.builder(
                controller: _titlePageController,
                itemCount: pageCount,
                onPageChanged: (idx) => setState(() => _titlePageIndex = idx),
                itemBuilder: (context, pageIdx) {
                  final start = pageIdx * itemsPerPage;
                  final end = (start + itemsPerPage).clamp(0, allTitles.length);
                  final pageItems = allTitles.sublist(start, end);

                  return Row(
                    children: List.generate(itemsPerPage, (slotIdx) {
                      if (slotIdx >= pageItems.length) {
                        return const Expanded(child: SizedBox());
                      }
                      final t = pageItems[slotIdx];
                      final unlocked = streak >= t.days;

                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                            decoration: BoxDecoration(
                              color: unlocked
                                  ? t.color.withValues(alpha: 0.14)
                                  : (isDark
                                      ? Colors.white.withValues(alpha: 0.04)
                                      : Colors.black.withValues(alpha: 0.05)),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: unlocked
                                    ? t.color.withValues(alpha: 0.6)
                                    : (isDark ? Colors.white12 : Colors.black12),
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  unlocked ? t.icon : Icons.lock_outline,
                                  color: unlocked
                                      ? t.color
                                      : (isDark ? Colors.white24 : Colors.black38),
                                  size: 22,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${t.days}d',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: unlocked
                                        ? (isDark ? Colors.white : AppTheme.inkDark)
                                        : (isDark ? Colors.grey : Colors.black54),
                                  ),
                                ),
                                Text(
                                  t.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: unlocked
                                        ? t.color
                                        : (isDark ? Colors.white38 : Colors.black45),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  );
                },
              ),
            ),
            if (pageCount > 1) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(pageCount, (idx) {
                  final isActive = idx == _titlePageIndex;
                  return GestureDetector(
                    onTap: () {
                      _titlePageController.animateToPage(
                        idx,
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeInOut,
                      );
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: isActive ? 18 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: isActive
                            ? AppTheme.primaryPurple
                            : (isDark ? Colors.white24 : Colors.black26),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  );
                }),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildActivePerks(int streak, List< Map<String, dynamic> > activeRewards) {
    final List<Widget> tiles = [];

    if (streak >= 100) {
      tiles.add(
        _buildPerkTile(
          icon: Icons.bolt,
          color: const Color(0xFFD97706),
          title: '1.1x All RP Multiplier',
          subtitle: 'Active while streak ≥ 100 days',
        ),
      );
    }

    for (final reward in activeRewards) {
      tiles.add(
        _buildPerkTile(
          icon: Icons.card_giftcard,
          color: AppTheme.primaryPurple,
          title: reward['title'] ?? 'Active Boost',
          subtitle: reward['subtitle'] ?? 'Active reward',
        ),
      );
    }

    if (tiles.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Column(
            children: [
              Icon(Icons.card_giftcard_outlined, size: 32, color: Colors.grey),
              SizedBox(height: 8),
              Text(
                'No active rewards yet',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 4),
              Text(
                'Keep your streak alive to unlock surprise boosts and perks!',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ],
          ),
        ),
      );
    }

    return Column(children: tiles);
  }

  Widget _buildPerkTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(icon, color: color),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
        trailing: const Icon(Icons.check_circle, color: AppTheme.accentTurquoise),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    int streak,
    int freezes,
    List< Map<String, dynamic> > activeRewards,
    bool isGuest,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentTitle = StreakHelper.getCurrentTitle(streak);
    final days = ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'];
    final completedDaysThisWeek = streak == 0 ? 0 : ((streak - 1) % 7) + 1;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // HERO FLAME + STREAK COUNT + TITLE
        Column(
          children: [
            Icon(
              Icons.local_fire_department,
              size: 72,
              color: streak > 0 ? Colors.orangeAccent : Colors.grey,
            ),
            Text(
              '$streak',
              style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold, height: 1),
            ),
            const SizedBox(height: 4),
            Text(
              'day streak!',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: streak > 0 ? Colors.orangeAccent : Colors.grey,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: currentTitle.color.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: currentTitle.color.withValues(alpha: 0.5)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(currentTitle.icon, size: 16, color: currentTitle.color),
                  const SizedBox(width: 6),
                  Text(
                    currentTitle.name,
                    style: TextStyle(fontWeight: FontWeight.bold, color: currentTitle.color),
                  ),
                ],
              ),
            ),
            if (isGuest) ...[
              const SizedBox(height: 8),
              const Text(
                'Sign in from Profile to track and save your daily streak.',
                style: TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ],
          ],
        ),
        const SizedBox(height: 20),

        // 7-DAY WEEKLY TRACKER
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(7, (i) {
                    final isDone = i < completedDaysThisWeek;
                    final isLastDay = i == 6;
                    return Column(
                      children: [
                        Text(days[i], style: const TextStyle(fontSize: 12, color: Colors.grey)),
                        const SizedBox(height: 8),
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isDone
                                ? Colors.amber
                                : (isDark
                                    ? Colors.white.withValues(alpha: 0.08)
                                    : Colors.black.withValues(alpha: 0.07)),
                            border: isDone
                                ? null
                                : Border.all(
                                    color: isLastDay
                                        ? const Color(0xFFD97706)
                                        : (isDark ? Colors.white24 : Colors.black26),
                                    width: isLastDay ? 1.5 : 1,
                                  ),
                          ),
                          child: Icon(
                            isDone
                                ? Icons.check
                                : (isLastDay ? Icons.star_border : null),
                            size: 18,
                            color: isDone ? Colors.black : const Color(0xFFD97706),
                          ),
                        ),
                      ],
                    );
                  }),
                ),
                const Divider(height: 22),
                Text(
                  completedDaysThisWeek == 7
                      ? 'Perfect week completed! +1 Freeze earned.'
                      : '$completedDaysThisWeek/7 days — keep going for a perfect week!',
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark ? Colors.white70 : AppTheme.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // STREAK FREEZE CARD
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: ListTile(
            leading: const Icon(Icons.ac_unit, color: Colors.lightBlueAccent, size: 28),
            title: Text(
              '$freezes Streak Freeze${freezes == 1 ? '' : 's'} Ready',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: const Text('Protects your streak if you miss a day', style: TextStyle(fontSize: 12)),
            trailing: IconButton(
              icon: const Icon(Icons.info_outline),
              onPressed: () => _showFreezeInfo(context),
            ),
          ),
        ),
        const SizedBox(height: 18),

        // COMPACT 4-ITEM PAGINATED STREAK TITLES
        const Text('Streak Titles', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        _buildTitlesCarousel(context, streak),
        const SizedBox(height: 20),

        // ACTIVE REWARDS & PERKS (ONLY EARNED)
        const Text('Active Rewards & Perks', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        _buildActivePerks(streak, activeRewards),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Streak')),
      body: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, authSnap) {
          final user = authSnap.data;
          if (user == null) {
            return _buildContent(context, 0, 0, const [], true);
          }
          return StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots(),
            builder: (context, docSnap) {
              final data = docSnap.data?.data() as Map<String, dynamic>? ?? {};
              final streak = (data['dailyStreak'] ?? 0) as int;
              final freezes = (data['freezeCount'] ?? 0) as int;
              final rawRewards = List<dynamic>.from(data['activeRewards'] ?? []);
              final activeRewards = rawRewards
                  .whereType()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList();

              return _buildContent(context, streak, freezes, activeRewards, false);
            },
          );
        },
      ),
    );
  }
}