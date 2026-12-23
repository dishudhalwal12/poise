import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import 'package:crypto/crypto.dart';

/// Live public Pinterest board sync via the public RSS endpoint
/// (`https://www.pinterest.com/{user}/{board}.rss`).
///
/// This is the fast 4-friend trip path from the PRD override: no login,
/// no cookies, no HTML scraping. The service is intentionally isolated
/// behind [BoardSyncService] so an Official API v5 implementation can
/// replace the transport later without touching storage or UI.

const String kBoardUserAgent =
    'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) '
    'AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36';

enum BoardSyncErrorKind {
  invalidUrl,
  notBoardLink,
  boardNotFoundOrPrivate,
  rateLimited,
  serverError,
  offline,
  emptyBoard,
  parseFailed,
}

class BoardSyncException implements Exception {
  const BoardSyncException(this.kind, this.message, {this.retryable = false});

  final BoardSyncErrorKind kind;
  final String message;

  /// True for 429/5xx/timeouts where the sync cadence should back off
  /// and retry instead of surfacing a hard failure immediately.
  final bool retryable;

  @override
  String toString() => message;
}

/// A normalized public board reference.
class BoardRef {
  const BoardRef({
    required this.username,
    required this.boardSlug,
    required this.canonicalUrl,
    required this.rssUrl,
  });

  final String username;
  final String boardSlug;
  final String canonicalUrl;
  final String rssUrl;

  /// Stable identity used for dedup and persistence.
  String get id => '$username/$boardSlug'.toLowerCase();

  String get displayName {
    final slug = boardSlug.replaceAll('-', ' ').trim();
    if (slug.isEmpty) return username;
    return '${slug[0].toUpperCase()}${slug.substring(1)}';
  }
}

class BoardPin {
  const BoardPin({
    required this.pinId,
    required this.title,
    required this.imageUrl,
    this.linkUrl,
    this.imageKey,
  });

  final String pinId;
  final String title;
  final String imageUrl;
  final String? linkUrl;

  /// Stable per-image key derived from the pinimg URL filename hash.
  /// The same pin appears under an opaque token id in RSS links but a
  /// numeric id in web DOM/XHR payloads; the image hash is identical
  /// across 236x/736x/originals renditions, so dedup keys on this.
  final String? imageKey;
}

/// Extracts the stable image key (filename without extension) from a
/// pinimg URL, e.g. `65ca7a096fb3abc5d7ed9396ee4c4270` from
/// `https://i.pinimg.com/736x/65/ca/7a/65ca7a096fb3abc5d7ed9396ee4c4270.jpg`.
/// Returns null when the URL has no usable filename.
String? pinImageKey(String imageUrl) {
  final uri = Uri.tryParse(imageUrl);
  final name = uri == null || uri.pathSegments.isEmpty
      ? null
      : uri.pathSegments.last;
  if (name == null || name.isEmpty) return null;
  final dot = name.lastIndexOf('.');
  final key = dot > 0 ? name.substring(0, dot) : name;
  return key.isEmpty ? null : key;
}

class BoardFetchResult {
  const BoardFetchResult({
    required this.title,
    required this.pins,
    this.notModified = false,
    this.etag,
    this.lastModified,
  });

  final String title;
  final List<BoardPin> pins;

  /// True when the server answered 304 to our conditional request:
  /// nothing changed, no re-parse or re-download needed.
  final bool notModified;

  /// Validators returned by the server (may be null; Pinterest RSS
  /// currently sends neither on most boards).
  final String? etag;
  final String? lastModified;
}

/// Matches `/pin/<id>/` where the id is numeric (older pins) …
final RegExp _numericPinRe = RegExp(r'/pin/(\d+)(?:/|$)');
/// … or the current opaque token id (`/pin/e1_ABc…/`).
final RegExp _tokenPinRe = RegExp(r'/pin/([^/?#]+)');

/// Extracts a stable pin id from a pin link/guid.
/// Numeric ids win; otherwise the opaque token segment is used (it is
/// stable per pin); final fallback is SHA-256 of the image URL.
String extractPinId({String? link, String? guid, required String imageUrl}) {
  for (final source in [link, guid]) {
    if (source == null || source.isEmpty) continue;
    final numeric = _numericPinRe.firstMatch(source);
    if (numeric != null) return numeric.group(1)!;
  }
  for (final source in [link, guid]) {
    if (source == null || source.isEmpty) continue;
    final token = _tokenPinRe.firstMatch(source);
    final value = token?.group(1);
    if (value != null && value.isNotEmpty) return value;
  }
  return sha256.convert(utf8.encode(imageUrl)).toString();
}

/// Upgrades a 236x Pinterest thumbnail URL to the 736x rendition.
String upgradePinImageUrl(String url) {
  return url.replaceFirst('/236x/', '/736x/');
}

String _xmlUnescape(String input) {
  return input
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'")
      .replaceAll('&#39;', "'")
      .replaceAll('&amp;', '&');
}

/// Parses a Pinterest board RSS document into pins. Pure function so the
/// transport and the parser can be tested independently.
BoardFetchResult parseBoardRss(String xml) {
  final titleMatch = RegExp(
    r'<channel>\s*<title>([\s\S]*?)</title>',
  ).firstMatch(xml);
  final title = titleMatch != null
      ? _xmlUnescape(titleMatch.group(1)!).trim()
      : '';

  final pins = <BoardPin>[];
  final itemRe = RegExp(r'<item>([\s\S]*?)</item>');
  final imgRe = RegExp(
    r'<img[^>]+src=[\x22\x27]([^\x22\x27]+)[\x22\x27]',
    caseSensitive: false,
  );
  final mediaRe = RegExp(
    r'<media:content[^>]+url=[\x22\x27]([^\x22\x27]+)[\x22\x27]',
    caseSensitive: false,
  );

  String tag(String block, String name) {
    final m = RegExp(
      '<$name>([\\s\\S]*?)</$name>',
    ).firstMatch(block);
    return m?.group(1)?.trim() ?? '';
  }

  for (final itemMatch in itemRe.allMatches(xml)) {
    final block = itemMatch.group(1)!;
    final description = _xmlUnescape(tag(block, 'description'));
    final mediaUrl = mediaRe.firstMatch(block)?.group(1);
    final imgUrl = mediaUrl ?? imgRe.firstMatch(description)?.group(1);
    if (imgUrl == null || imgUrl.isEmpty) continue;

    final link = _xmlUnescape(tag(block, 'link'));
    final guid = _xmlUnescape(tag(block, 'guid'));
    pins.add(
      BoardPin(
        pinId: extractPinId(
          link: link.isEmpty ? null : link,
          guid: guid.isEmpty ? null : guid,
          imageUrl: imgUrl,
        ),
        title: _xmlUnescape(tag(block, 'title')),
        imageUrl: imgUrl,
        linkUrl: link.isEmpty ? null : link,
        imageKey: pinImageKey(imgUrl),
      ),
    );
  }

  return BoardFetchResult(title: title, pins: pins);
}

/// Normalizes user input into a [BoardRef] without any network access.
/// Handles missing schemes, regional subdomains (`in.`, `www.`, `m.`),
/// trailing slashes, `.rss` suffixes and tracking query parameters.
/// Short links (`pin.it/...`) need [resolve] first.
BoardRef normalizeBoardUrl(String input) {
  var raw = input.trim();
  if (raw.isEmpty) {
    throw const BoardSyncException(
      BoardSyncErrorKind.invalidUrl,
      'Paste a Pinterest board URL first.',
    );
  }
  if (!raw.contains('://')) raw = 'https://$raw';
  final uri = Uri.tryParse(raw);
  if (uri == null || uri.host.isEmpty) {
    throw const BoardSyncException(
      BoardSyncErrorKind.invalidUrl,
      'That does not look like a Pinterest URL.',
    );
  }
  final host = uri.host.toLowerCase();
  final isPinterest = RegExp(r'(^|\.)pinterest\.[a-z.]+$').hasMatch(host);
  final isShortLink = host == 'pin.it';
  if (!isPinterest && !isShortLink) {
    throw BoardSyncException(
      BoardSyncErrorKind.invalidUrl,
      'That link is not on pinterest.com. Paste the board URL from Pinterest.',
    );
  }
  if (isShortLink) {
    // Caller must resolve redirects first (see resolveBoardRef).
    throw const BoardSyncException(
      BoardSyncErrorKind.notBoardLink,
      'That is a short link — resolving it failed. Paste the full board URL instead.',
    );
  }

  final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  if (segments.length < 2) {
    throw const BoardSyncException(
      BoardSyncErrorKind.notBoardLink,
      'That link does not point to a board. Open the board in Pinterest and copy its URL.',
    );
  }
  if (segments[0].toLowerCase() == 'pin') {
    throw const BoardSyncException(
      BoardSyncErrorKind.notBoardLink,
      'That link opens a single pin, not a board. Open the board itself and copy its URL.',
    );
  }

  final username = segments[0];
  var slug = segments[1];
  if (slug.toLowerCase().endsWith('.rss')) {
    slug = slug.substring(0, slug.length - 4);
  }
  if (username.isEmpty || slug.isEmpty) {
    throw const BoardSyncException(
      BoardSyncErrorKind.invalidUrl,
      'That does not look like a Pinterest board URL.',
    );
  }

  final canonical = 'https://www.pinterest.com/$username/$slug';
  return BoardRef(
    username: username,
    boardSlug: slug,
    canonicalUrl: canonical,
    rssUrl: '$canonical.rss',
  );
}

class BoardSyncService {
  const BoardSyncService();

  HttpClient _client() {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15)
      ..userAgent = kBoardUserAgent;
    return client;
  }

  /// Resolves short links (e.g. `pin.it/...`) by following redirects to
  /// the canonical board URL, then normalizes. Already-canonical board
  /// URLs short-circuit without a network request.
  Future<BoardRef> resolveBoardRef(String input) async {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return normalizeBoardUrl(trimmed);
    final candidate = trimmed.contains('://') ? trimmed : 'https://$trimmed';
    final uri = Uri.tryParse(candidate);
    final host = uri?.host.toLowerCase() ?? '';
    final needsResolve =
        host == 'pin.it' || (uri?.pathSegments.length ?? 0) < 2;
    if (!needsResolve) return normalizeBoardUrl(trimmed);

    final client = _client();
    try {
      final request = await client.getUrl(Uri.parse(candidate))
        ..followRedirects = true
        ..maxRedirects = 5;
      final response = await request.close().timeout(
        const Duration(seconds: 15),
      );
      await response.drain<void>();
      final redirects = response.redirects;
      final Uri finalUri = redirects.isNotEmpty
          ? redirects.last.location
          : Uri.parse(candidate);
      return normalizeBoardUrl(finalUri.toString());
    } on BoardSyncException {
      rethrow;
    } on TimeoutException {
      throw const BoardSyncException(
        BoardSyncErrorKind.offline,
        'Timed out resolving that link. Check your connection and try again.',
        retryable: true,
      );
    } on SocketException {
      throw const BoardSyncException(
        BoardSyncErrorKind.offline,
        'No connection. Pinterest sync needs internet once; synced poses stay available offline.',
        retryable: true,
      );
    } finally {
      client.close(force: true);
    }
  }

  /// Fetches and parses a board's RSS feed.
  ///
  /// Throws [BoardSyncException] with a user-actionable message:
  /// 404/403 → board missing or private, 429/5xx → retryable, socket or
  /// timeout → offline/retryable, 200 with zero usable items → empty.
  Future<BoardFetchResult> fetchBoard(
    BoardRef board, {
    String? etag,
    String? lastModified,
  }) async {
    final client = _client();
    try {
      final request = await client.getUrl(Uri.parse(board.rssUrl))
        ..followRedirects = true
        ..maxRedirects = 5;
      if (etag != null && etag.isNotEmpty) {
        request.headers.set(HttpHeaders.ifNoneMatchHeader, etag);
      }
      if (lastModified != null && lastModified.isNotEmpty) {
        request.headers.set(HttpHeaders.ifModifiedSinceHeader, lastModified);
      }
      final response = await request.close().timeout(
        const Duration(seconds: 20),
      );
      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 20));
      final status = response.statusCode;
      final responseEtag = response.headers.value(HttpHeaders.etagHeader);
      final responseLastModified = response.headers.value(
        HttpHeaders.lastModifiedHeader,
      );
      if (status == 304) {
        await response.drain<void>();
        return BoardFetchResult(
          title: '',
          pins: const [],
          notModified: true,
          etag: responseEtag,
          lastModified: responseLastModified,
        );
      }
      if (status == 200) {
        final parsed = parseBoardRss(body);
        if (parsed.pins.isEmpty) {
          throw const BoardSyncException(
            BoardSyncErrorKind.emptyBoard,
            'This board has no photos yet, or its feed is empty.',
          );
        }
        return BoardFetchResult(
          title: parsed.title,
          pins: parsed.pins,
          etag: responseEtag,
          lastModified: responseLastModified,
        );
      }
      if (status == 404 || status == 403) {
        throw const BoardSyncException(
          BoardSyncErrorKind.boardNotFoundOrPrivate,
          'Board not found or private — check the URL and that the board is public.',
        );
      }
      if (status == 429) {
        throw const BoardSyncException(
          BoardSyncErrorKind.rateLimited,
          'Pinterest rate-limited — try again shortly',
        );
      }
      if (status >= 500 && status < 600) {
        throw BoardSyncException(
          BoardSyncErrorKind.serverError,
          'Pinterest is unavailable right now — try again shortly.',
        );
      }
      throw BoardSyncException(
        BoardSyncErrorKind.serverError,
        'Pinterest returned $status while fetching the board.',
        retryable: status >= 500,
      );
    } on BoardSyncException {
      rethrow;
    } on TimeoutException {
      throw const BoardSyncException(
        BoardSyncErrorKind.offline,
        'Timed out fetching the board. Check your connection and try again.',
        retryable: true,
      );
    } on SocketException {
      throw const BoardSyncException(
        BoardSyncErrorKind.offline,
        'No connection. Pinterest sync needs internet once; synced poses stay available offline.',
        retryable: true,
      );
    } finally {
      client.close(force: true);
    }
  }

  /// Downloads the first URL that returns 200 (callers pass the 736x
  /// upgrade first, then the original RSS image URL) into [destPath].
  /// Returns true when a file was written.
  Future<bool> downloadFirstOk(List<String> urls, String destPath) async {
    final dest = File(destPath);
    if (await dest.exists() && await dest.length() > 0) return true;
    for (final url in urls) {
      final client = _client();
      try {
        final request = await client.getUrl(Uri.parse(url))
          ..followRedirects = true
          ..maxRedirects = 5;
        final response = await request.close().timeout(
          const Duration(seconds: 25),
        );
        if (response.statusCode != 200) {
          await response.drain<void>();
          continue;
        }
        final bytes = await response
            .fold<BytesBuilder>(BytesBuilder(), (b, chunk) => b..add(chunk))
            .timeout(const Duration(seconds: 25))
            .then((b) => b.takeBytes());
        if (bytes.isEmpty) continue;
        await dest.parent.create(recursive: true);
        await dest.writeAsBytes(bytes, flush: true);
        return true;
      } catch (_) {
        // Try the next candidate URL.
      } finally {
        client.close(force: true);
      }
    }
    return false;
  }
}

/// Human-friendly relative time for board/deck timestamps.
String relativeTimeLabel(DateTime? time) {
  if (time == null) return 'never synced';
  final diff = DateTime.now().difference(time);
  if (diff.inSeconds < 45) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  return '${diff.inDays}d ago';
}
