import '../../../core/utils/file_names.dart';

/// One item of a public Google Drive folder.
class DriveFolderEntry {
  final String id;
  final String name;
  final bool isFolder;

  const DriveFolderEntry({
    required this.id,
    required this.name,
    required this.isFolder,
  });

  bool get isPdf => !isFolder && isPdfFileName(name);

  /// Task videos stored next to their PDF ("Task 1.mp4").
  bool get isVideo => !isFolder && isVideoFileName(name);
}

/// A parsed `drive.google.com/embeddedfolderview?id=…` page: Google's
/// public, key-less listing of a folder shared with "Anyone with the link".
class DriveFolderPage {
  final String? title;
  final List<DriveFolderEntry> entries;

  const DriveFolderPage({required this.title, required this.entries});

  static final _entry = RegExp(
    r'<div class="flip-entry" id="entry-([A-Za-z0-9_-]+)"[\s\S]*?'
    r'<a href="([^"]+)"[\s\S]*?'
    r'<div class="flip-entry-title">([^<]*)</div>',
  );
  static final _title = RegExp(r'<title>([^<]*)</title>');

  static DriveFolderPage parse(String html) {
    return DriveFolderPage(
      title: switch (_title.firstMatch(html)?[1]) {
        final t? when t.trim().isNotEmpty => _unescape(t.trim()),
        _ => null,
      },
      entries: [
        for (final m in _entry.allMatches(html))
          DriveFolderEntry(
            id: m[1]!,
            name: _unescape(m[3]!.trim()),
            isFolder: m[2]!.contains('/folders/'),
          ),
      ],
    );
  }

  static String _unescape(String s) => s
      .replaceAll('&amp;', '&')
      .replaceAll('&#39;', "'")
      .replaceAll('&quot;', '"')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>');
}
