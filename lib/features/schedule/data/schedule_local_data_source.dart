import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Picks the schedule .xlsx and keeps a private copy in app storage.
class ScheduleLocalDataSource {
  static const _storedName = 'schedule.xlsx';

  Future<File> _storedFile() async {
    final dir = await getApplicationSupportDirectory();
    return File(p.join(dir.path, _storedName));
  }

  /// Opens the system file picker. Returns the file bytes, or `null` when
  /// the user cancels.
  Future<Uint8List?> pickXlsx() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['xlsx'],
    );
    if (files.isEmpty) return null;
    return files.first.readAsBytes();
  }

  Future<void> store(Uint8List bytes) async {
    final file = await _storedFile();
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(file.path);
  }

  /// Bytes of the stored copy, or `null` if none was imported yet.
  Future<Uint8List?> readStored() async {
    final file = await _storedFile();
    if (!await file.exists()) return null;
    return file.readAsBytes();
  }
}
