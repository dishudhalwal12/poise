import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/theme/poise_theme.dart';

/// Faithfully ported Poise Onboarding screen from the teammate's repo:
/// warm rust gradient, tilted `Pose #1` / `Pose #2` cards, floating purple/blue/red
/// badges, split-accent headline (`Frame Your Perfect Pose`), and pill CTA.
class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({
    super.key,
    required this.hasItems,
    required this.isBusy,
    required this.onGetStarted,
    required this.onExploreDeck,
    this.notice,
    this.onSyncBoardUrl,
  });

  final bool hasItems;
  final bool isBusy;
  final VoidCallback onGetStarted;
  final VoidCallback onExploreDeck;
  final String? notice;

  /// Optional Pinterest board sync from first launch. When null the field
  /// is hidden (keeps the widget usable in previews/tests).
  final Future<bool> Function(String url)? onSyncBoardUrl;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: poiseOnboardingGradient),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              keyboardDismissBehavior:
                  ScrollViewKeyboardDismissBehavior.onDrag,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
            children: [
              const SizedBox(height: 28),
              const Text(
                'Poise',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                  color: Colors.white,
                ),
              ),
              const Spacer(),
              // Tilted showcase cards + 3 floating badges.
              SizedBox(
                width: 288,
                height: 308,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: 10,
                      top: 20,
                      child: Transform.rotate(
                        angle: -10 * math.pi / 180,
                        child: const _OnboardingCard(
                          assetPath: 'assets/images/onboarding_left.jpg',
                          title: 'Pose #1',
                          subtitle: 'Local import',
                        ),
                      ),
                    ),
                    Positioned(
                      right: 10,
                      top: 38,
                      child: Transform.rotate(
                        angle: 8 * math.pi / 180,
                        child: const _OnboardingCard(
                          assetPath: 'assets/images/onboarding_right.jpg',
                          title: 'Pose #2',
                          subtitle: 'Local import',
                        ),
                      ),
                    ),
                    const Positioned(
                      left: -4,
                      top: 158,
                      child: _FloatingBadge(
                        color: PoiseColors.badgePurple,
                        icon: Icons.camera_alt_outlined,
                      ),
                    ),
                    const Positioned(
                      right: 34,
                      top: 4,
                      child: _FloatingBadge(
                        color: PoiseColors.badgeBlue,
                        icon: Icons.add_photo_alternate_outlined,
                      ),
                    ),
                    const Positioned(
                      right: 8,
                      bottom: 22,
                      child: _FloatingBadge(
                        color: PoiseColors.badgeRed,
                        icon: Icons.favorite_rounded,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 0, 22, 22),
                child: Column(
                  children: [
                    const Text.rich(
                      TextSpan(
                        text: 'Frame Your\n',
                        children: [
                          TextSpan(
                            text: 'Perfect',
                            style: TextStyle(color: PoiseColors.accent),
                          ),
                          TextSpan(text: ' Pose'),
                        ],
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                        height: 1.14,
                        letterSpacing: -0.4,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 14),
                    const SizedBox(
                      width: 300,
                      child: Text(
                        'Collect poses you love, then line them up with live ML pose matching.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.45,
                          color: Color(0xC7FFFFFF),
                        ),
                      ),
                    ),
                    const SizedBox(height: 26),
                    PoiseCtaPill(
                      label: hasItems ? 'Add Photos' : 'Get Started',
                      isBusy: isBusy,
                      onPressed: onGetStarted,
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: onExploreDeck,
                      child: const Text(
                        'Explore pose deck',
                        style: TextStyle(
                          color: PoiseColors.inkSecondary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (onSyncBoardUrl != null) ...[
                      const SizedBox(height: 14),
                      SizedBox(
                        width: 330,
                        child: _OnboardingBoardField(onSync: onSyncBoardUrl!),
                      ),
                    ],
                    if (notice != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: PoiseColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: PoiseColors.border),
                        ),
                        child: Text(
                          notice!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: PoiseColors.inkBody,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          ),
          ),
          ),
          ),
        ),
      ),
    );
  }
}

/// Reusable dark pill CTA button with the red-orange heart circle and chevrons.
class PoiseCtaPill extends StatelessWidget {
  const PoiseCtaPill({
    super.key,
    required this.label,
    required this.onPressed,
    this.isBusy = false,
  });

  final String label;
  final VoidCallback onPressed;
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: isBusy ? 0.55 : 1,
      child: InkWell(
        onTap: isBusy ? null : onPressed,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: PoiseColors.border),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF3A3A3E), Color(0xFF2A2A2E)],
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: poiseRejectGradient,
                  boxShadow: [
                    BoxShadow(
                      color: PoiseColors.redOrange.withValues(alpha: 0.45),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.favorite_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              Expanded(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(
                width: 36,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: Color(0x38FFFFFF),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: Color(0x70FFFFFF),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: Color(0xC0FFFFFF),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnboardingCard extends StatelessWidget {
  const _OnboardingCard({
    required this.assetPath,
    required this.title,
    required this.subtitle,
  });

  final String assetPath;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 158,
      height: 238,
      decoration: BoxDecoration(
        color: PoiseColors.surface,
        borderRadius: BorderRadius.circular(26),
        boxShadow: const [
          BoxShadow(
            color: Color(0x73000000),
            blurRadius: 32,
            offset: Offset(0, 12),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(assetPath, fit: BoxFit.cover),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.55, 1.0],
                colors: [Colors.transparent, Color(0xBB000000)],
              ),
            ),
          ),
          Positioned(
            left: 14,
            bottom: 12,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 10,
                    color: Color(0xC7FFFFFF),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FloatingBadge extends StatelessWidget {
  const _FloatingBadge({required this.color, required this.icon});

  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: const [
          BoxShadow(
            color: Color(0x59000000),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Icon(icon, color: Colors.white, size: 17),
    );
  }
}


/// Pinterest board URL field shown under the onboarding CTA so a trip
/// friend can sync the shared board on first launch.
class _OnboardingBoardField extends StatefulWidget {
  const _OnboardingBoardField({required this.onSync});

  final Future<bool> Function(String url) onSync;

  @override
  State<_OnboardingBoardField> createState() => _OnboardingBoardFieldState();
}

class _OnboardingBoardFieldState extends State<_OnboardingBoardField> {
  final _ctrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final url = _ctrl.text.trim();
    if (url.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      final ok = await widget.onSync(url);
      if (ok && mounted) _ctrl.clear();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xCC121214),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: PoiseColors.border),
      ),
      padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _ctrl,
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.go,
              onSubmitted: (_) => _submit(),
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: const InputDecoration(
                hintText: 'Paste a Pinterest board URL',
                hintStyle: TextStyle(color: Color(0x99FFFFFF)),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: _busy ? null : _submit,
            style: FilledButton.styleFrom(
              backgroundColor: PoiseColors.purpleHi,
              foregroundColor: Colors.white,
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            child: Text(
              _busy ? 'Syncing…' : 'Sync',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
