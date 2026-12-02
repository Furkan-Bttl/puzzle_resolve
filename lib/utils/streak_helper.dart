import 'package:flutter/material.dart';

class StreakTitle {
  final int days;
  final String name;
  final IconData icon;
  final Color color;

  const StreakTitle({
    required this.days,
    required this.name,
    required this.icon,
    required this.color,
  });
}

class StreakHelper {
  static const List<StreakTitle> titles = [
    StreakTitle(days: 0, name: 'Newcomer', icon: Icons.eco, color: Colors.grey),
    StreakTitle(days: 7, name: 'Rising', icon: Icons.trending_up, color: Colors.lightBlueAccent),
    StreakTitle(days: 30, name: 'Tactician', icon: Icons.psychology, color: Colors.tealAccent),
    StreakTitle(days: 100, name: 'Mastermind', icon: Icons.military_tech, color: Colors.purpleAccent),
    StreakTitle(days: 200, name: 'Golden', icon: Icons.workspace_premium, color: Colors.amber),
    StreakTitle(days: 365, name: 'Interstellar', icon: Icons.auto_awesome, color: Colors.orangeAccent),
  ];

  static StreakTitle getCurrentTitle(int streak) {
    StreakTitle current = titles.first;
    for (final t in titles) {
      if (streak >= t.days) current = t;
    }
    return current;
  }

  static String formatCompact(int number) {
    if (number >= 1000000) {
      return '${(number / 1000000).toStringAsFixed(1)}M';
    }
    if (number >= 1000) {
      return '${(number / 1000).toStringAsFixed(1)}k';
    }
    return '$number';
  }
}