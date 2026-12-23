// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poise_client/poise_client.dart';

import '../../core/constants/pose_constants.dart';
import '../../core/theme/poise_theme.dart';
import '../../providers/client_provider.dart';
import '../../providers/pose_templates_provider.dart';
import '../../screens/sign_in_screen.dart';
import '../../widgets/pose_silhouette_view.dart';
import '../camera/pose_camera_screen.dart';
import 'create_template_sheet.dart';

/// Feature 1: Community Pose Templates Feed.
///
/// Displays curated and user-uploaded reference poses from Serverpod with
/// category filtering, pull-to-refresh, authentication-gated uploads, and
/// selection preview ready to hand off to Feature 2 (Live Pose Matcher Camera).
class PoseFeedScreen extends ConsumerWidget {
  const PoseFeedScreen({super.key});

  Future<void> _openSignInDialog(BuildContext context) async {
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

  Future<void> _openUploadSheet(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final isSignedIn = ref.read(isAuthenticatedProvider);
    if (!isSignedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sign in to upload a reference pose template.'),
        ),
      );
      await _openSignInDialog(context);
      return;
    }

    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: PoiseColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const CreateTemplateSheet(),
    );

    if (created == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pose template published to library.')),
      );
    }
  }

  void _onTemplateTap(BuildContext context, PoseTemplate template) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: PoiseColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _TemplateDetailSheet(template: template),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedCategory = ref.watch(selectedCategoryProvider);
    final templatesAsync = ref.watch(poseTemplatesProvider);
    final isSignedIn = ref.watch(isAuthenticatedProvider);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: const BoxDecoration(
                color: PoiseColors.accent,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'poise',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                fontSize: 22,
              ),
            ),
          ],
        ),
        actions: [
          if (isSignedIn)
            IconButton(
              tooltip: 'Sign out',
              onPressed: () async {
                await ref.read(isAuthenticatedProvider.notifier).signOut();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Signed out.')),
                  );
                }
              },
              icon: const Icon(Icons.logout_rounded),
            )
          else
            TextButton.icon(
              onPressed: () => _openSignInDialog(context),
              icon: const Icon(
                Icons.person_outline_rounded,
                size: 18,
                color: PoiseColors.accent,
              ),
              label: const Text(
                'Sign in',
                style: TextStyle(
                  color: PoiseColors.accent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          const SizedBox(width: 6),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Reference Library',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Pick a community pose to align in the live matcher camera.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: PoiseColors.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: PoseConstants.categories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final category = PoseConstants.categories[index];
                final isSelected = category == selectedCategory;
                return ChoiceChip(
                  label: Text(category),
                  selected: isSelected,
                  showCheckmark: false,
                  selectedColor: PoiseColors.accent,
                  backgroundColor: PoiseColors.surface,
                  side: BorderSide(
                    color: isSelected ? PoiseColors.accent : PoiseColors.border,
                  ),
                  labelStyle: TextStyle(
                    color: isSelected
                        ? PoiseColors.accentInk
                        : PoiseColors.inkPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                  onSelected: (_) => ref
                      .read(selectedCategoryProvider.notifier)
                      .select(category),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: templatesAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(color: PoiseColors.accent),
              ),
              error: (error, _) => _FeedErrorView(
                message: '$error',
                onRetry: () =>
                    ref.read(poseTemplatesProvider.notifier).refresh(),
              ),
              data: (templates) {
                if (templates.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.auto_awesome_outlined,
                            size: 42,
                            color: PoiseColors.inkMuted,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'No poses in "$selectedCategory" yet',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Be the first to upload a reference pose for this category.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: PoiseColors.inkSecondary),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return RefreshIndicator(
                  color: PoiseColors.accent,
                  onRefresh: () =>
                      ref.read(poseTemplatesProvider.notifier).refresh(),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final crossAxisCount = constraints.maxWidth >= 900
                          ? 4
                          : constraints.maxWidth >= 600
                          ? 3
                          : 2;
                      return GridView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: crossAxisCount,
                          mainAxisSpacing: 14,
                          crossAxisSpacing: 14,
                          childAspectRatio: 0.74,
                        ),
                        itemCount: templates.length,
                        itemBuilder: (context, index) {
                          final template = templates[index];
                          return _PoseTemplateCard(
                            template: template,
                            onTap: () => _onTemplateTap(context, template),
                          );
                        },
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openUploadSheet(context, ref),
        backgroundColor: PoiseColors.accent,
        foregroundColor: PoiseColors.accentInk,
        icon: const Icon(Icons.add_a_photo_outlined),
        label: const Text(
          'Upload Pose',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _PoseTemplateCard extends StatelessWidget {
  const _PoseTemplateCard({
    required this.template,
    required this.onTap,
  });

  final PoseTemplate template;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Ink(
        decoration: BoxDecoration(
          color: PoiseColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: PoiseColors.border),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(17),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    PoseSilhouetteView(imageUrl: template.imageUrl),
                    Positioned(
                      left: 10,
                      top: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: PoiseColors.border.withValues(alpha: 0.8),
                          ),
                        ),
                        child: Text(
                          template.category,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: PoiseColors.inkPrimary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      template.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        const Icon(
                          Icons.center_focus_strong_outlined,
                          size: 13,
                          color: PoiseColors.accent,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          template.createdByUserId == null
                              ? 'Curated • 8 joints'
                              : 'Community • 8 joints',
                          style: const TextStyle(
                            fontSize: 11,
                            color: PoiseColors.inkSecondary,
                          ),
                        ),
                      ],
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

class _TemplateDetailSheet extends StatelessWidget {
  const _TemplateDetailSheet({required this.template});

  final PoseTemplate template;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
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
          Row(
            children: [
              SizedBox(
                width: 96,
                height: 120,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: PoseSilhouetteView(imageUrl: template.imageUrl),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: PoiseColors.accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        template.category,
                        style: const TextStyle(
                          color: PoiseColors.accent,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      template.title,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      '8 tracked joint angles loaded and ready for the live matcher camera.',
                      style: TextStyle(
                        color: PoiseColors.inkSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PoseCameraScreen(template: template),
                ),
              );
            },
            style: FilledButton.styleFrom(
              backgroundColor: PoiseColors.accent,
              foregroundColor: PoiseColors.accentInk,
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.camera_alt_outlined),
            label: const Text(
              'Use This Pose',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _FeedErrorView extends StatelessWidget {
  const _FeedErrorView({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.wifi_off_rounded,
              size: 42,
              color: PoiseColors.error,
            ),
            const SizedBox(height: 12),
            const Text(
              'Could not load pose templates',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: PoiseColors.inkSecondary,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }
}
