// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poise_client/poise_client.dart';

import '../../core/theme/poise_theme.dart';
import '../../providers/captured_shot_provider.dart';
import '../../providers/client_provider.dart';
import '../../providers/leaderboard_provider.dart';
import '../../screens/sign_in_screen.dart';

/// Modal bottom sheet allowing a user to publish a [CapturedPoseShot] to the
/// shared Serverpod Community Gallery & Leaderboard.
class PublishMatchSheet extends ConsumerStatefulWidget {
  const PublishMatchSheet({
    super.key,
    required this.shot,
    this.isReelSequence = false,
  });

  final CapturedPoseShot shot;
  final bool isReelSequence;

  @override
  ConsumerState<PublishMatchSheet> createState() => _PublishMatchSheetState();
}

class _PublishMatchSheetState extends ConsumerState<PublishMatchSheet> {
  final _nameController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _isPublishing = false;
  String? _errorMessage;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _openSignInSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: PoiseColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SizedBox(
          height: MediaQuery.of(sheetContext).size.height * 0.72,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: SignInScreen(
              child: Builder(
                builder: (ctx) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (Navigator.of(ctx).canPop()) {
                      Navigator.of(ctx).pop();
                    }
                  });
                  return const Center(
                    child: CircularProgressIndicator(color: PoiseColors.accent),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _publish() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final isSignedIn = ref.read(isAuthenticatedProvider);
    if (!isSignedIn) {
      await _openSignInSheet();
      if (!mounted || !ref.read(isAuthenticatedProvider)) return;
    }

    setState(() {
      _isPublishing = true;
      _errorMessage = null;
    });

    try {
      await ref
          .read(leaderboardProvider.notifier)
          .publishShot(
            shot: widget.shot,
            userName: _nameController.text.trim(),
            isReelSequence: widget.isReelSequence,
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on PoiseException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isPublishing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Publish failed: $e';
        _isPublishing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isSignedIn = ref.watch(isAuthenticatedProvider);

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 24 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: PoiseColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Publish to Leaderboard',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Compressed to WebP (max 1080px) and shared with the community.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: PoiseColors.inkSecondary,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  SizedBox(
                    width: 84,
                    height: 108,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.memory(
                        widget.shot.bytes,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.shot.templateTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _StatPill(
                              label: '${widget.shot.matchScore.round()}% Match',
                              color: widget.shot.matchScore >= 85
                                  ? PoiseColors.success
                                  : PoiseColors.accent,
                            ),
                            if (widget.shot.wasLevel)
                              const _StatPill(
                                label: 'LEVEL',
                                color: PoiseColors.success,
                              ),
                            if (widget.isReelSequence)
                              const _StatPill(
                                label: 'REEL',
                                color: PoiseColors.warning,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              TextFormField(
                controller: _nameController,
                enabled: !_isPublishing,
                maxLength: 48,
                decoration: const InputDecoration(
                  labelText: 'Your display name',
                  hintText: 'e.g. Maya Lin',
                ),
                validator: (value) {
                  if ((value?.trim() ?? '').isEmpty) {
                    return 'Enter a display name for the leaderboard.';
                  }
                  return null;
                },
              ),
              if (!isSignedIn) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: PoiseColors.accent.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: PoiseColors.accent.withValues(alpha: 0.3),
                    ),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.lock_outline_rounded,
                        size: 16,
                        color: PoiseColors.accent,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'You will be prompted to sign in before publishing.',
                          style: TextStyle(
                            color: PoiseColors.inkSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (_errorMessage != null) ...[
                const SizedBox(height: 12),
                Text(
                  _errorMessage!,
                  style: const TextStyle(
                    color: PoiseColors.error,
                    fontSize: 13,
                  ),
                ),
              ],
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _isPublishing ? null : _publish,
                style: FilledButton.styleFrom(
                  backgroundColor: PoiseColors.accent,
                  foregroundColor: PoiseColors.accentInk,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: _isPublishing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: PoiseColors.accentInk,
                        ),
                      )
                    : const Icon(Icons.publish_rounded),
                label: Text(
                  _isPublishing ? 'Compressing & Uploading...' : 'Publish Now',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
