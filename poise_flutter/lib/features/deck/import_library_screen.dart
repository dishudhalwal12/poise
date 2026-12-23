import 'dart:ui';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/poise_theme.dart';
import '../../core/utils/board_sync_service.dart';
import '../../providers/board_sync_provider.dart';
import '../../providers/client_provider.dart';
import '../../providers/pose_deck_provider.dart';
import '../../providers/pose_templates_provider.dart';
import '../../screens/sign_in_screen.dart';
import '../../widgets/deck_pose_image.dart';
import '../onboarding/onboarding_screen.dart';
import 'pinterest_board_import_screen.dart';
import '../templates/create_template_sheet.dart';

/// Faithfully ported Import / Library screen from the teammate's repo, enhanced
/// with a Serverpod **Upload to Community** flow that extracts real ML Kit
/// angles on mobile and saves templates to PostgreSQL.
class ImportLibraryScreen extends ConsumerStatefulWidget {
  const ImportLibraryScreen({
    super.key,
    required this.onImportLocalPhotos,
    required this.onOpenDetail,
    this.isBusy = false,
  });

  final VoidCallback onImportLocalPhotos;
  final ValueChanged<DeckPoseItem> onOpenDetail;
  final bool isBusy;

  @override
  ConsumerState<ImportLibraryScreen> createState() =>
      _ImportLibraryScreenState();
}

class _ImportLibraryScreenState extends ConsumerState<ImportLibraryScreen> {
  bool _pinterestOpen = false;
  bool _pinBusy = false;
  final TextEditingController _boardUrlCtrl = TextEditingController();

  @override
  void dispose() {
    _boardUrlCtrl.dispose();
    super.dispose();
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg)),
    );
  }

  Future<void> _syncFromBoardInput() async {
    final url = _boardUrlCtrl.text.trim();
    if (url.isEmpty) {
      _showSnack('Paste a Pinterest board URL first.');
      return;
    }
    setState(() => _pinBusy = true);
    try {
      final outcome = await ref.read(boardSyncProvider.notifier).linkBoard(url);
      if (!mounted) return;
      if (outcome.isError) {
        _showSnack('Sync failed: ${outcome.errorMessage}');
      } else {
        _boardUrlCtrl.clear();
        _showSnack(
          outcome.newCount > 0
              ? 'Synced · +${outcome.newCount} new poses'
              : 'Board up to date',
        );
      }
    } on BoardSyncException catch (e) {
      if (mounted) _showSnack(e.message);
    } catch (e) {
      if (mounted) _showSnack('Sync failed: $e');
    } finally {
      if (mounted) setState(() => _pinBusy = false);
    }
  }

  Future<void> _openWebImport(LinkedBoard board) async {
    final count = await Navigator.of(context).push<int>(
      MaterialPageRoute<int>(
        builder: (_) => PinterestBoardImportWebView(board: board),
      ),
    );
    if (!mounted || count == null || count == 0) return;
    _showSnack('Imported $count pins');
  }

  Future<void> _syncExistingBoard(String boardId) async {
    final outcome = await ref.read(boardSyncProvider.notifier).syncBoard(boardId, force: true);
    if (!mounted) return;
    _showSnack(
      outcome.isError
          ? 'Sync failed: ${outcome.errorMessage}'
          : outcome.newCount > 0
          ? 'Synced · +${outcome.newCount} new poses'
          : 'Board up to date',
    );
  }

  Future<void> _openCommunityUpload() async {
    final isSignedIn = ref.read(isAuthenticatedProvider);
    if (!isSignedIn) {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: PoiseColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (sheetContext) => SizedBox(
          height: MediaQuery.of(sheetContext).size.height * 0.72,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: SignInScreen(
              child: Builder(
                builder: (ctx) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (Navigator.of(ctx).canPop()) Navigator.of(ctx).pop();
                  });
                  return const Center(
                    child: CircularProgressIndicator(
                      color: PoiseColors.purpleHi,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
      if (!mounted || !ref.read(isAuthenticatedProvider)) return;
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

    if (created == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pose published to Serverpod community library!'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final deck = ref.watch(poseDeckProvider);

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
            child: Row(
              children: [
                const SizedBox(width: 40),
                Expanded(
                  child: Column(
                    children: [
                      const Text(
                        'Import',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Library · ${deck.items.length} poses',
                        style: const TextStyle(
                          fontSize: 12,
                          color: PoiseColors.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                PoiseCircleButton(
                  size: 40,
                  icon: Icons.refresh_rounded,
                  tooltip: 'Sync Serverpod community poses',
                  onPressed: () {
                    ref.read(poseTemplatesProvider.notifier).refresh();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Syncing Serverpod community library...'),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PoiseCtaPill(
                    label: 'Add Photos',
                    isBusy: widget.isBusy,
                    onPressed: widget.onImportLocalPhotos,
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _openCommunityUpload,
                    style: OutlinedButton.styleFrom(
                      backgroundColor: PoiseColors.surface,
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: PoiseColors.border),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    icon: const Icon(
                      Icons.cloud_upload_outlined,
                      color: PoiseColors.purpleHi,
                      size: 18,
                    ),
                    label: const Text(
                      'Upload to Community Library (Serverpod)',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: () =>
                        setState(() => _pinterestOpen = !_pinterestOpen),
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: PoiseColors.surface,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: PoiseColors.border),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Pinterest board URL',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: PoiseColors.surfaceElevated,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: PoiseColors.border),
                            ),
                            child: const Text(
                              'RSS',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: PoiseColors.inkBody,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_pinterestOpen) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xB8141416),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: PoiseColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Public board sync over RSS: paste a board link and new pins join your deck. Already-synced poses are never duplicated, and rejected poses stay rejected.',
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.45,
                              color: PoiseColors.inkBody,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _boardUrlCtrl,
                            keyboardType: TextInputType.url,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _syncFromBoardInput(),
                            style: const TextStyle(color: Colors.white, fontSize: 14),
                            decoration: InputDecoration(
                              hintText: 'pinterest.com/username/board',
                              hintStyle: const TextStyle(color: PoiseColors.inkMuted),
                              filled: true,
                              fillColor: PoiseColors.backgroundDeep,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(999),
                                borderSide: const BorderSide(color: PoiseColors.border),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(999),
                                borderSide: const BorderSide(color: PoiseColors.border),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(999),
                                borderSide: const BorderSide(color: PoiseColors.purpleHi),
                              ),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            ),
                          ),
                          const SizedBox(height: 10),
                          FilledButton(
                            onPressed: _pinBusy ? null : _syncFromBoardInput,
                            style: FilledButton.styleFrom(
                              backgroundColor: PoiseColors.purpleHi,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            child: Text(
                              _pinBusy ? 'Syncing…' : 'Sync Board',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (ref.watch(boardSyncProvider).hasBoards) ...[
                    const SizedBox(height: 26),
                    const Text(
                      'LINKED BOARDS',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.54,
                        color: PoiseColors.inkSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (final board in ref.watch(boardSyncProvider).boards) ...[
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: PoiseColors.surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: PoiseColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    board.displayName.isNotEmpty
                                        ? board.displayName
                                        : board.id,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    board.lastError != null
                                        ? board.lastError!
                                        : '${board.pinCount} pins · synced ${relativeTimeLabel(board.lastSyncedAt)}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: board.lastError != null
                                          ? PoiseColors.error
                                          : PoiseColors.inkSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  const Text(
                                    'RSS syncs latest 25 · Use Full Import for older pins',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: PoiseColors.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: ref.watch(boardSyncProvider).syncingBoardId == board.id
                                  ? null
                                  : () => _syncExistingBoard(board.id),
                              child: const Text('Sync now'),
                            ),
                            TextButton(
                              onPressed: () => ref
                                  .read(boardSyncProvider.notifier)
                                  .unlinkBoard(board.id),
                              style: TextButton.styleFrom(
                                foregroundColor: PoiseColors.error,
                              ),
                              child: const Text('Unlink'),
                            ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                onPressed: () => _openWebImport(board),
                                icon: const Icon(
                                  Icons.open_in_browser_rounded,
                                  size: 16,
                                ),
                                label: const Text('Import All Pins (WebView)'),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                  const SizedBox(height: 26),
                  const Text(
                    'LIBRARY',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.54,
                      color: PoiseColors.inkSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (deck.items.isEmpty)
                    const Text(
                      'No photos yet. Tap "Add Photos" to import from this phone.',
                      style: TextStyle(color: PoiseColors.inkSecondary),
                    )
                  else
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 14,
                            crossAxisSpacing: 14,
                            childAspectRatio: 0.82,
                          ),
                      itemCount: deck.items.length,
                      itemBuilder: (context, index) {
                        final item = deck.items[index];
                        final num = deck.poseNumberFor(item);
                        return InkWell(
                          onTap: () => widget.onOpenDetail(item),
                          borderRadius: BorderRadius.circular(22),
                          child: Container(
                            decoration: BoxDecoration(
                              color: PoiseColors.surface,
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(color: PoiseColors.border),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                DeckPoseImage(
                                  item: item,
                                  alignment: Alignment.topCenter,
                                ),
                                const Positioned(
                                  left: 0,
                                  right: 0,
                                  bottom: 0,
                                  height: 100,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          Colors.transparent,
                                          Color(0x90000000),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  left: 12,
                                  bottom: 44,
                                  child: Text(
                                    'Pose #$num',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                Positioned(
                                  left: 12,
                                  bottom: 10,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(999),
                                    child: BackdropFilter(
                                      filter: ImageFilter.blur(
                                        sigmaX: 6,
                                        sigmaY: 6,
                                      ),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: PoiseColors.badgeBg,
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                          border: Border.all(
                                            color: PoiseColors.border,
                                          ),
                                        ),
                                        child: Text(
                                          item.statusLabel,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: PoiseColors.inkBody,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
