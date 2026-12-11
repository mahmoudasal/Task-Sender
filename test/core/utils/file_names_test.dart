import 'package:flutter_test/flutter_test.dart';
import 'package:task_sender/core/utils/file_names.dart';

void main() {
  test('fileStem drops only the last extension', () {
    expect(fileStem('Task 1.mp4'), 'Task 1');
    expect(fileStem('Session 1 - Task.pdf'), 'Session 1 - Task');
    expect(fileStem('No extension'), 'No extension');
  });

  test('recognises PDFs and videos in any case', () {
    expect(isPdfFileName('Task 1.PDF'), isTrue);
    expect(isVideoFileName('task 2.MP4'), isTrue);
    expect(isVideoFileName('clip.mov'), isTrue);
    expect(isVideoFileName('Task 1.pdf'), isFalse);
    expect(isPdfFileName('maze.sprite3.zip'), isFalse);
  });

  test('maps file names to MIME types', () {
    expect(mimeTypeForFileName('a.pdf'), 'application/pdf');
    expect(mimeTypeForFileName('a.mp4'), 'video/mp4');
    expect(mimeTypeForFileName('a.mov'), 'video/quicktime');
    expect(mimeTypeForFileName('a.bin'), 'application/octet-stream');
  });
}
