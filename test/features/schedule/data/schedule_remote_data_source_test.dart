import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:task_sender/core/network/http_downloader.dart';
import 'package:task_sender/features/schedule/data/schedule_remote_data_source.dart';

/// Serves canned responses on loopback so the downloader is tested without
/// the internet.
void main() {
  late HttpServer server;
  late String base;
  final xlsxBytes = [0x50, 0x4B, 0x03, 0x04, 1, 2, 3, 4];

  setUp(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    base = 'http://${server.address.host}:${server.port}';
    server.listen((req) async {
      final res = req.response;
      switch (req.uri.path) {
        case '/ok':
          res.headers.contentType = ContentType(
            'application',
            'vnd.openxmlformats-officedocument.spreadsheetml.sheet',
          );
          res.add(xlsxBytes);
        case '/redirect':
          res.statusCode = HttpStatus.temporaryRedirect;
          res.headers.set(HttpHeaders.locationHeader, '$base/ok');
        case '/login':
          res.headers.contentType = ContentType.html;
          res.write('<html>Sign in</html>');
        case '/forbidden':
          res.statusCode = HttpStatus.forbidden;
        case '/missing':
          res.statusCode = HttpStatus.notFound;
        case '/text':
          res.headers.contentType = ContentType.binary;
          res.write('not a zip');
      }
      await res.close();
    });
  });

  tearDown(() => server.close(force: true));

  final source = ScheduleRemoteDataSource();

  Matcher failsWith(DownloadError error) =>
      throwsA(isA<DownloadException>().having((e) => e.error, 'error', error));

  test('returns the bytes of an xlsx response', () async {
    expect(await source.download('$base/ok'), xlsxBytes);
  });

  test('follows redirects (Google export redirects once)', () async {
    expect(await source.download('$base/redirect'), xlsxBytes);
  });

  test('an HTML sign-in page means the sheet is not shared', () {
    expect(source.download('$base/login'), failsWith(DownloadError.notShared));
  });

  test('403 means the sheet is not shared', () {
    expect(
      source.download('$base/forbidden'),
      failsWith(DownloadError.notShared),
    );
  });

  test('404 means the sheet was not found', () {
    expect(source.download('$base/missing'), failsWith(DownloadError.notFound));
  });

  test('a non-zip body is not an xlsx', () {
    expect(
      source.download('$base/text'),
      failsWith(DownloadError.invalidContent),
    );
  });

  test('an unreachable server is reported as offline', () async {
    final closed = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = closed.port;
    await closed.close();
    expect(
      source.download('http://127.0.0.1:$port/ok'),
      failsWith(DownloadError.offline),
    );
  });
}
