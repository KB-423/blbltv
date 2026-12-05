import 'package:bili_tv/core/utils/video_url_resolver.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('VideoUrlResolver.resolveUrls', () {
    test('prefers stable backup URLs before base URL', () {
      final resolved = VideoUrlResolver.resolveUrls({
        'baseUrl': 'https://upos-sz-mirrorcos.bilivideo.com/base.m4s',
        'backupUrl': [
          'https://upos-sz-mirrorali.bilivideo.com/backup.m4s',
          'https://upos-sz-mirrorhw.bilivideo.com/backup.m4s',
        ],
      });

      expect(resolved, [
        'https://upos-sz-mirrorali.bilivideo.com/backup.m4s',
        'https://upos-sz-mirrorhw.bilivideo.com/backup.m4s',
        'https://upos-sz-mirrorcos.bilivideo.com/base.m4s',
      ]);
    });

    test('keeps non-MCDN base ahead of MCDN backups', () {
      final resolved = VideoUrlResolver.resolveUrls({
        'baseUrl': 'https://upos-sz-mirrorhw.bilivideo.com/base.m4s',
        'backupUrl': [
          'https://x.mcdn.bilivideo.com/backup.m4s?xy_usource=upos-sz-mirrorali.bilivideo.com',
        ],
      });

      expect(resolved, [
        'https://upos-sz-mirrorhw.bilivideo.com/base.m4s',
        'https://upos-sz-mirrorali.bilivideo.com/backup.m4s?xy_usource=upos-sz-mirrorali.bilivideo.com',
      ]);
    });

    test('cleans MCDN addresses when no stable URL exists', () {
      final resolved = VideoUrlResolver.resolveUrls({
        'baseUrl': 'http://10.0.0.8:8082/base.m4s',
      });

      expect(resolved, ['https://upos-sz-mirrorcos.bilivideo.com/base.m4s']);
    });

    test('deduplicates cleaned candidates and ignores empty values', () {
      final resolved = VideoUrlResolver.resolveUrls({
        'baseUrl': 'https://upos-sz-mirrorcos.bilivideo.com/same.m4s',
        'backupUrl': ['', 'https://upos-sz-mirrorcos.bilivideo.com/same.m4s'],
      });

      expect(resolved, ['https://upos-sz-mirrorcos.bilivideo.com/same.m4s']);
    });

    test('returns an empty list when the track has no URLs', () {
      expect(VideoUrlResolver.resolveUrls(const {}), isEmpty);
      expect(VideoUrlResolver.resolveUrl(const {}), isEmpty);
    });
  });
}
