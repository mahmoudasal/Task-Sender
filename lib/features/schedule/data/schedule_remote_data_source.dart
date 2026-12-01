import 'dart:typed_data';

import '../../../core/network/http_downloader.dart';

/// Downloads the schedule workbook from its Google Sheets export URL.
class ScheduleRemoteDataSource {
  static const _maxBytes = 20 * 1024 * 1024;

  final HttpDownloader _downloader;

  ScheduleRemoteDataSource({HttpDownloader? downloader})
    : _downloader = downloader ?? HttpDownloader();

  /// Throws [DownloadException].
  Future<Uint8List> download(String url) => _downloader.downloadBytes(
    url,
    maxBytes: _maxBytes,
    looksValid: startsWithZipMagic,
  );
}
