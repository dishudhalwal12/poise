import 'package:flutter_test/flutter_test.dart';
import 'package:poise/core/utils/board_sync_service.dart';

const _sampleRss = '''
<rss version="2.0"><channel>
<title>Weddings</title>
<item>
  <title>Newly engaged? Planning tips.</title>
  <link>https://www.pinterest.com/pin/1234567890123/</link>
  <description>&lt;a href=&quot;https://www.pinterest.com/pin/1234567890123/&quot;&gt;&lt;img src=&quot;https://i.pinimg.com/236x/ab/cd/ef/abcdef.jpg&quot;&gt;&lt;/a&gt;Newly engaged?</description>
  <guid>https://www.pinterest.com/pin/1234567890123/</guid>
</item>
<item>
  <title>Token pin</title>
  <link>https://www.pinterest.com/pin/e1_AfqPShyToken123/</link>
  <description>&lt;img src=&quot;https://i.pinimg.com/236x/11/22/33/112233.jpg&quot;&gt;</description>
  <media:content url="https://i.pinimg.com/736x/11/22/33/112233.jpg" />
</item>
</channel></rss>
''';

void main() {
  group('normalizeBoardUrl', () {
    test('regional domain + tracking params normalize to www rss', () {
      final ref = normalizeBoardUrl(
        'https://in.pinterest.com/MarthaStewart/Weddings/?utm_source=share',
      );
      expect(ref.canonicalUrl, 'https://www.pinterest.com/MarthaStewart/Weddings');
      expect(ref.rssUrl, 'https://www.pinterest.com/MarthaStewart/Weddings.rss');
      expect(ref.id, 'marthastewart/weddings');
    });

    test('strips .rss suffix and missing scheme', () {
      final ref = normalizeBoardUrl('pinterest.co.uk/user/my-board.rss extra'.split(' ').first);
      expect(ref.boardSlug, 'my-board');
      expect(ref.rssUrl, 'https://www.pinterest.com/user/my-board.rss');
    });

    test('pin link is rejected as not a board', () {
      expect(
        () => normalizeBoardUrl('https://www.pinterest.com/pin/123/'),
        throwsA(
          isA<BoardSyncException>().having(
            (e) => e.kind,
            'kind',
            BoardSyncErrorKind.notBoardLink,
          ),
        ),
      );
    });

    test('short link needs resolution first', () {
      expect(
        () => normalizeBoardUrl('https://pin.it/abc123'),
        throwsA(isA<BoardSyncException>()),
      );
    });

    test('non-pinterest host rejected', () {
      expect(
        () => normalizeBoardUrl('https://example.com/user/board'),
        throwsA(isA<BoardSyncException>()),
      );
    });
  });

  group('parseBoardRss', () {
    test('parses channel title and pins with numeric and token ids', () {
      final result = parseBoardRss(_sampleRss);
      expect(result.title, 'Weddings');
      expect(result.pins, hasLength(2));
      expect(result.pins[0].pinId, '1234567890123');
      expect(result.pins[0].imageUrl, contains('/236x/'));
      expect(result.pins[1].pinId, 'e1_AfqPShyToken123');
      // media:content wins over description img
      expect(result.pins[1].imageUrl, contains('/736x/'));
    });
  });

  group('helpers', () {
    test('upgradePinImageUrl swaps 236x for 736x only', () {
      expect(
        upgradePinImageUrl('https://i.pinimg.com/236x/a/b.jpg'),
        'https://i.pinimg.com/736x/a/b.jpg',
      );
      expect(
        upgradePinImageUrl('https://i.pinimg.com/736x/a/b.jpg'),
        'https://i.pinimg.com/736x/a/b.jpg',
      );
    });

    test('extractPinId falls back to sha256 of image url', () {
      final id = extractPinId(imageUrl: 'https://i.pinimg.com/x.jpg');
      expect(id, hasLength(64));
      expect(extractPinId(imageUrl: 'https://i.pinimg.com/x.jpg'), id);
    });

    test('pinImageKey extracts stable filename hash across renditions', () {
      expect(
        pinImageKey('https://i.pinimg.com/236x/65/ca/7a/65ca7a096fb3abc5d7ed9396ee4c4270.jpg'),
        '65ca7a096fb3abc5d7ed9396ee4c4270',
      );
      expect(
        pinImageKey('https://i.pinimg.com/736x/65/ca/7a/65ca7a096fb3abc5d7ed9396ee4c4270.jpg'),
        '65ca7a096fb3abc5d7ed9396ee4c4270',
      );
      expect(pinImageKey('https://example.com/noext'), 'noext');
    });

    test('relativeTimeLabel buckets', () {
      expect(relativeTimeLabel(null), 'never synced');
      expect(relativeTimeLabel(DateTime.now()), 'just now');
      expect(
        relativeTimeLabel(DateTime.now().subtract(const Duration(minutes: 5))),
        '5m ago',
      );
    });
  });
}
