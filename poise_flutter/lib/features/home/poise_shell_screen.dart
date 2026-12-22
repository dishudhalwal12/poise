// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/theme/poise_theme.dart';
import '../leaderboard/leaderboard_screen.dart';
import '../templates/pose_feed_screen.dart';

/// Root navigation shell connecting the Pose Library and Live Leaderboard.
class PoiseShellScreen extends StatefulWidget {
  const PoiseShellScreen({super.key});

  @override
  State<PoiseShellScreen> createState() => _PoiseShellScreenState();
}

class _PoiseShellScreenState extends State<PoiseShellScreen> {
  int _selectedIndex = 0;

  static const _screens = [
    PoseFeedScreen(),
    LeaderboardScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: _screens),
      bottomNavigationBar: NavigationBar(
        backgroundColor: PoiseColors.surface,
        indicatorColor: PoiseColors.accent.withValues(alpha: 0.2),
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.grid_view_outlined),
            selectedIcon: Icon(
              Icons.grid_view_rounded,
              color: PoiseColors.accent,
            ),
            label: 'Library',
          ),
          NavigationDestination(
            icon: Icon(Icons.emoji_events_outlined),
            selectedIcon: Icon(
              Icons.emoji_events_rounded,
              color: PoiseColors.accent,
            ),
            label: 'Leaderboard',
          ),
        ],
      ),
    );
  }
}
