import 'package:flutter_test/flutter_test.dart';
import 'package:task_sender/features/tasks/domain/drive_link.dart';

void main() {
  const id = '1AbCdEfGhIjKlMnOpQrStUvWxYz';

  String? url(String link) => switch (DriveLink.parse(link)) {
    DriveFileLink(:final downloadUrl) => downloadUrl,
    _ => null,
  };

  const expected =
      'https://drive.usercontent.google.com/download?id=$id'
      '&export=download&confirm=t';

  test('parses the "Copy link" file URL', () {
    expect(
      url('https://drive.google.com/file/d/$id/view?usp=sharing'),
      expected,
    );
  });

  test('parses open?id= and uc?id= links', () {
    expect(url('https://drive.google.com/open?id=$id'), expected);
    expect(url('https://drive.google.com/uc?id=$id&export=download'), expected);
  });

  test('detects folder links', () {
    expect(
      DriveLink.parse('https://drive.google.com/drive/folders/$id?usp=sharing'),
      isA<DriveFolderLink>().having((l) => l.folderId, 'folderId', id),
    );
  });

  test('rejects other hosts and garbage', () {
    expect(
      DriveLink.parse('https://example.com/file/d/$id'),
      isA<NotDriveLink>(),
    );
    expect(DriveLink.parse('not a link'), isA<NotDriveLink>());
    expect(
      DriveLink.parse('https://drive.google.com/open?id=../../x'),
      isA<NotDriveLink>(),
    );
  });
}
