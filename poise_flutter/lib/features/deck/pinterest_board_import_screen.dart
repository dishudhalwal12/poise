// ignore_for_file: deprecated_member_use
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/theme/poise_theme.dart';
import '../../core/utils/board_sync_service.dart';
import '../../providers/board_sync_provider.dart';

/// In-App WebView full-board importer.
///
/// Pinterest's public RSS only ever returns the latest ~25 pins, so a
/// 194-pin board cannot be imported through RSS alone. This screen loads
/// the public board page in a real WebView (JavaScript on, normal
/// persistent cookies: if Pinterest shows a login wall after ~25 pins the
/// user can sign in on Pinterest's own page — Poise never reads or asks
/// for credentials) and collects pin ids + image URLs from the DOM and
/// from `BoardFeedResource` responses while scrolling.
///
/// Collected pins are handed to `BoardSyncNotifier.importWebPins`, which
/// downloads/caches them locally and merges only brand-new pin ids into
/// the deck — exactly like RSS sync, just with the full board.
class PinterestBoardImportWebView extends ConsumerStatefulWidget {
  const PinterestBoardImportWebView({super.key, required this.board});

  final LinkedBoard board;

  @override
  ConsumerState<PinterestBoardImportWebView> createState() =>
      _PinterestBoardImportWebViewState();
}

class _PinterestBoardImportWebViewState
    extends ConsumerState<PinterestBoardImportWebView> {
  WebViewController? _controller;
  final Map<String, String> _found = {};
  bool _autoScroll = false;
  bool _importing = false;
  int _noNewStreak = 0;
  Timer? _scrollTimer;

  String get _title =>
      widget.board.displayName.isNotEmpty
          ? widget.board.displayName
          : widget.board.id;

  @override
  void dispose() {
    _scrollTimer?.cancel();
    super.dispose();
  }

  void _onCollectorMessage(JavaScriptMessage message) {
    try {
      final decoded = jsonDecode(message.message);
      if (decoded is! Map<String, dynamic>) return;
      final pins = decoded['pins'];
      if (pins is! List) return;
      var changed = false;
      for (final entry in pins) {
        if (entry is! Map) continue;
        final pinId = entry['pinId']?.toString() ?? '';
        final imageUrl = entry['imageUrl']?.toString() ?? '';
        if (pinId.isEmpty || imageUrl.isEmpty) continue;
        if (!_found.containsKey(pinId)) {
          _found[pinId] = imageUrl;
          changed = true;
        }
      }
      if (changed && mounted) setState(() {});
    } catch (_) {
      // Collector payloads are best-effort; ignore malformed messages.
    }
  }

  Future<void> _injectCollector() async {
    try {
      await _controller?.runJavaScript(_collectorJs);
    } catch (_) {
      // Page may be navigating; the next page-finished inject will retry.
    }
  }

  Future<void> _collectNow() async {
    try {
      await _controller?.runJavaScript(
        'window.__poiseCollect && window.__poiseCollect();',
      );
    } catch (_) {}
  }

  void _setAutoScroll(bool enabled) {
    if (!mounted) return;
    setState(() => _autoScroll = enabled);
    if (!enabled) {
      _scrollTimer?.cancel();
      _scrollTimer = null;
      return;
    }
    _noNewStreak = 0;
    _scrollTimer?.cancel();
    _scrollTimer = Timer.periodic(const Duration(milliseconds: 900), (_) async {
      final before = _found.length;
      try {
        await _controller?.runJavaScript(
          'window.scrollBy(0, Math.floor(window.innerHeight * 0.9));'
          'window.__poiseCollect && window.__poiseCollect();',
        );
      } catch (_) {
        return;
      }
      // Give any BoardFeedResource response from this scroll a moment
      // to land and post through the collector before judging novelty.
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (!mounted) return;
      if (_found.length == before) {
        _noNewStreak++;
        if (_noNewStreak >= 4) {
          // Four consecutive scrolls with nothing new: stop so we
          // never spam Pinterest with endless scrolling.
          _setAutoScroll(false);
        }
      } else {
        _noNewStreak = 0;
      }
    });
  }

  Future<void> _importPins() async {
    if (_importing || _found.isEmpty) return;
    _scrollTimer?.cancel();
    setState(() {
      _autoScroll = false;
      _importing = true;
    });
    final pins = [
      for (final entry in _found.entries)
        BoardPin(pinId: entry.key, title: '', imageUrl: entry.value, imageKey: pinImageKey(entry.value)),
    ];
    final outcome = await ref
        .read(boardSyncProvider.notifier)
        .importWebPins(widget.board, pins);
    if (!mounted) return;
    Navigator.of(context).pop(outcome.newCount);
  }

  @override
  Widget build(BuildContext context) {
    final controller =
        _controller ??= WebViewController()
          ..setJavaScriptMode(JavaScriptMode.unrestricted)
          ..setBackgroundColor(PoiseColors.background)
          ..addJavaScriptChannel(
            'PoisePinCollector',
            onMessageReceived: _onCollectorMessage,
          )
          ..setNavigationDelegate(
            NavigationDelegate(
              onPageStarted: (_) => _injectCollector(),
              onPageFinished: (_) async {
                await _injectCollector();
                await _collectNow();
              },
              onNavigationRequest: (request) {
                final host = request.url.isEmpty
                    ? ''
                    : (Uri.tryParse(request.url)?.host.toLowerCase() ?? '');
                final allowed =
                    host == 'pinterest.com' ||
                    host.endsWith('.pinterest.com') ||
                    host == 'pin.it' ||
                    host.endsWith('.pinimg.com');
                return allowed
                    ? NavigationDecision.navigate
                    : NavigationDecision.prevent;
              },
            ),
          )
          ..loadRequest(Uri.parse(widget.board.canonicalUrl));

    return Scaffold(
      backgroundColor: PoiseColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Row(
                children: [
                  _CircleIconButton(
                    icon: Icons.close_rounded,
                    tooltip: 'Close importer',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const Text(
                          'Pinterest board · full import',
                          style: TextStyle(
                            fontSize: 12,
                            color: PoiseColors.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _CircleIconButton(
                    icon: Icons.refresh_rounded,
                    tooltip: 'Reload board',
                    onPressed: () => controller.reload(),
                  ),
                ],
              ),
            ),
            Expanded(child: WebViewWidget(controller: controller)),
            Container(
              decoration: const BoxDecoration(
                color: PoiseColors.surface,
                border: Border(top: BorderSide(color: PoiseColors.border)),
              ),
              padding: EdgeInsets.fromLTRB(
                16,
                12,
                16,
                MediaQuery.of(context).padding.bottom + 12,
              ),
              child: Row(
                children: [
                  Text(
                    'Found ${_found.length} pins',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  OutlinedButton(
                    onPressed: _importing
                        ? null
                        : () => _setAutoScroll(!_autoScroll),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _autoScroll
                          ? PoiseColors.purpleHi
                          : Colors.white,
                      side: BorderSide(
                        color: _autoScroll
                            ? PoiseColors.purpleHi
                            : PoiseColors.border,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: Text(_autoScroll ? 'Stop scrolling' : 'Auto-scroll'),
                  ),
                  const SizedBox(width: 10),
                  FilledButton(
                    onPressed: (_found.isEmpty || _importing)
                        ? null
                        : _importPins,
                    style: FilledButton.styleFrom(
                      backgroundColor: PoiseColors.purpleHi,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: Text(
                      _importing
                          ? 'Importing…'
                          : 'Import ${_found.length} Pins',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: PoiseColors.surface,
            shape: BoxShape.circle,
            border: Border.all(color: PoiseColors.border),
          ),
          child: Icon(icon, size: 19, color: Colors.white),
        ),
      ),
    );
  }
}

/// JS injected into the board page. Collects `{pinId, imageUrl}` pairs
/// from DOM anchors/images and from BoardFeedResource-style JSON passing
/// through fetch/XHR, upgrading thumbnails to 736x. Posts snapshots to
/// the `PoisePinCollector` JavaScript channel. Pinterest's own scripts
/// are untouched besides these observation hooks.
const String _collectorJs = r'''
(function () {
  if (window.__poiseCollectorInstalled) { window.__poiseCollect(); return; }
  window.__poiseCollectorInstalled = true;
  var found = new Map();
  function upgrade(u) {
    return u.replace('/236x/', '/736x/').replace('/474x/', '/736x/');
  }
  function clean(u) {
    try { return upgrade(new URL(u, location.href).href.split('?')[0]); }
    catch (e) { return upgrade(u); }
  }
  function add(pinId, url) {
    if (!pinId || !url) return;
    var c = clean(url);
    if (c.indexOf('pinimg.com') === -1) return;
    if (!found.has(pinId)) found.set(pinId, c);
  }
  function walk(o, depth) {
    if (!o || depth > 10) return;
    if (Array.isArray(o)) { o.forEach(function (v) { walk(v, depth + 1); }); return; }
    if (typeof o === 'object') {
      var id = o.id || o.pin_id || o.pinId;
      var url = null;
      if (o.images && typeof o.images === 'object') {
        var keys = ['orig', '736x', '474x', '236x'];
        for (var i = 0; i < keys.length; i++) {
          var im = o.images[keys[i]];
          if (im && im.url) { url = im.url; break; }
        }
      }
      if (!url && typeof o.url === 'string' && o.url.indexOf('pinimg.com') !== -1) {
        url = o.url;
      }
      if (id && url) add(String(id), url);
      Object.values(o).forEach(function (v) { walk(v, depth + 1); });
    }
  }
  function scanDom() {
    document.querySelectorAll('a[href*="/pin/"]').forEach(function (a) {
      var m = a.href.match(/\/pin\/([A-Za-z0-9_-]+)\/?/);
      if (!m) return;
      var img = a.querySelector('img');
      if (!img) return;
      add(m[1], img.currentSrc || img.src || '');
    });
    document.querySelectorAll('img[src*="pinimg.com"]').forEach(function (img) {
      var a = img.closest ? img.closest('a') : null;
      var href = a ? a.href : '';
      var m = href.match(/\/pin\/([A-Za-z0-9_-]+)/);
      if (!m) return;
      add(m[1], img.currentSrc || img.src || '');
    });
  }
  function emit() {
    scanDom();
    try {
      var pins = [];
      found.forEach(function (imageUrl, pinId) {
        pins.push({ pinId: pinId, imageUrl: imageUrl });
      });
      PoisePinCollector.postMessage(JSON.stringify({ pins: pins }));
    } catch (e) {}
  }
  window.__poiseCollect = emit;
  var origFetch = window.fetch;
  if (origFetch) {
    window.fetch = function () {
      var p = origFetch.apply(this, arguments);
      if (p && p.then) {
        p.then(function (res) {
          try {
            res.clone().text().then(function (t) {
              try { walk(JSON.parse(t), 0); emit(); } catch (e) {}
            }).catch(function () {});
          } catch (e) {}
        });
      }
      return p;
    };
  }
  var origOpen = XMLHttpRequest.prototype.open;
  var origSend = XMLHttpRequest.prototype.send;
  XMLHttpRequest.prototype.open = function () {
    return origOpen.apply(this, arguments);
  };
  XMLHttpRequest.prototype.send = function () {
    this.addEventListener('load', function () {
      try {
        var t = this.responseText;
        if (t && t.charAt(0) === '{') { walk(JSON.parse(t), 0); emit(); }
      } catch (e) {}
    });
    return origSend.apply(this, arguments);
  };
  emit();
})();
''';
