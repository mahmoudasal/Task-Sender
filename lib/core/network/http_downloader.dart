import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../utils/download_progress.dart';

export '../utils/download_progress.dart';

/// Why a download failed.
enum DownloadError {
  /// No connection, DNS failure, timeout, or server error.
  offline,

  /// A sign-in / HTML page came back: the file is not shared with
  /// "Anyone with the link".
  notShared,

  /// 400 / 404: the link points to nothing.
  notFound,

  /// The body is not the expected file type (or is too large).
  invalidContent,
}

class DownloadException implements Exception {
  final DownloadError error;
  const DownloadException(this.error);

  @override
  String toString() => 'DownloadException(${error.name})';
}

/// Minimal GET downloader on `dart:io` (no extra HTTP package needed),
/// used for Google Sheets / Drive links.
class HttpDownloader {
  static const _timeout = Duration(seconds: 30);

  final HttpClient Function() _clientFactory;

  HttpDownloader({HttpClient Function()? clientFactory})
    : _clientFactory = clientFactory ?? HttpClient.new;

  /// Downloads into memory. Throws [DownloadException].
  Future<Uint8List> downloadBytes(
    String url, {
    required int maxBytes,
    required bool Function(Uint8List head) looksValid,
  }) async {
    final builder = BytesBuilder(copy: false);
    await _get(url, (response) async {
      await for (final chunk in response.timeout(_timeout)) {
        builder.add(chunk);
        if (builder.length > maxBytes) {
          throw const DownloadException(DownloadError.invalidContent);
        }
      }
    });
    final bytes = builder.takeBytes();
    if (!looksValid(bytes)) {
      throw const DownloadException(DownloadError.invalidContent);
    }
    return bytes;
  }

  /// Downloads a (small) text/HTML page, e.g. a public Drive folder
  /// listing. Throws [DownloadException].
  Future<String> fetchText(String url, {int maxBytes = 2 * 1024 * 1024}) async {
    final builder = BytesBuilder(copy: false);
    await _get(url, allowHtml: true, (response) async {
      await for (final chunk in response.timeout(_timeout)) {
        builder.add(chunk);
        if (builder.length > maxBytes) {
          throw const DownloadException(DownloadError.invalidContent);
        }
      }
    });
    return utf8.decode(builder.takeBytes(), allowMalformed: true);
  }

  /// Streams the body into [target] (overwritten). Throws
  /// [DownloadException]; a partial [target] is deleted on failure.
  Future<void> downloadToFile(
    String url,
    File target, {
    required int maxBytes,
    required bool Function(List<int> head) looksValid,
    DownloadProgress? onProgress,
  }) async {
    try {
      await _get(url, (response) async {
        final total = response.contentLength >= 0
            ? response.contentLength
            : null;
        final sink = target.openWrite();
        var received = 0;
        var checkedHead = false;
        try {
          await for (final chunk in response.timeout(_timeout)) {
            if (!checkedHead) {
              checkedHead = true;
              if (!looksValid(chunk)) {
                throw const DownloadException(DownloadError.invalidContent);
              }
            }
            received += chunk.length;
            if (received > maxBytes) {
              throw const DownloadException(DownloadError.invalidContent);
            }
            sink.add(chunk);
            onProgress?.call(received, total);
          }
        } finally {
          await sink.close();
        }
        if (!checkedHead) {
          throw const DownloadException(DownloadError.invalidContent);
        }
      });
    } catch (_) {
      if (await target.exists()) await target.delete();
      rethrow;
    }
  }

  Future<void> _get(
    String url,
    Future<void> Function(HttpClientResponse response) read, {
    bool allowHtml = false,
  }) async {
    final client = _clientFactory()..connectionTimeout = _timeout;
    try {
      final request = await client.getUrl(Uri.parse(url)).timeout(_timeout);
      request.followRedirects = true;
      request.maxRedirects = 8;
      final response = await request.close().timeout(_timeout);

      switch (response.statusCode) {
        case HttpStatus.ok:
          break;
        case HttpStatus.notFound || HttpStatus.badRequest:
          throw const DownloadException(DownloadError.notFound);
        case HttpStatus.unauthorized || HttpStatus.forbidden:
          throw const DownloadException(DownloadError.notShared);
        default:
          throw const DownloadException(DownloadError.offline);
      }
      if (!allowHtml && response.headers.contentType?.mimeType == 'text/html') {
        // Google's sign-in page for files that are not shared publicly.
        throw const DownloadException(DownloadError.notShared);
      }
      await read(response);
    } on DownloadException {
      rethrow;
    } on SocketException {
      throw const DownloadException(DownloadError.offline);
    } on TimeoutException {
      throw const DownloadException(DownloadError.offline);
    } on HandshakeException {
      throw const DownloadException(DownloadError.offline);
    } on HttpException {
      throw const DownloadException(DownloadError.offline);
    } finally {
      client.close(force: true);
    }
  }
}

/// PDF files start with "%PDF".
bool startsWithPdfMagic(List<int> head) =>
    head.length >= 4 &&
    head[0] == 0x25 &&
    head[1] == 0x50 &&
    head[2] == 0x44 &&
    head[3] == 0x46;

/// .xlsx and .zip files are both zip archives: they start with "PK".
bool startsWithZipMagic(List<int> head) =>
    head.length >= 2 && head[0] == 0x50 && head[1] == 0x4B;
