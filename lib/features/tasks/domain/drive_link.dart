/// Parsed Google Drive share link for the tasks .zip.
sealed class DriveLink {
  const DriveLink();

  /// Accepts the links Drive gives under Share → Copy link:
  /// * `https://drive.google.com/file/d/<id>/view?usp=sharing`
  /// * `https://drive.google.com/open?id=<id>`
  /// * `https://drive.google.com/uc?id=<id>&export=download`
  static DriveLink parse(String input) {
    final uri = Uri.tryParse(input.trim());
    if (uri == null ||
        !(uri.host == 'drive.google.com' ||
            uri.host == 'drive.usercontent.google.com' ||
            uri.host == 'docs.google.com')) {
      return const NotDriveLink();
    }
    final folderId = RegExp(r'/folders/([A-Za-z0-9_-]{10,})')
        .firstMatch(uri.path)?[1];
    if (folderId != null) return DriveFolderLink(folderId);

    final fromPath = RegExp(r'/file/d/([A-Za-z0-9_-]{10,})')
        .firstMatch(uri.path)?[1];
    final fromQuery = uri.queryParameters['id'];
    final id = fromPath ?? fromQuery;
    if (id == null || !RegExp(r'^[A-Za-z0-9_-]{10,}$').hasMatch(id)) {
      return const NotDriveLink();
    }
    return DriveFileLink(id);
  }
}

class DriveFileLink extends DriveLink {
  final String fileId;
  const DriveFileLink(this.fileId);

  /// Direct download that also skips Drive's "can't scan for viruses"
  /// page shown for files over ~100 MB.
  String get downloadUrl =>
      'https://drive.usercontent.google.com/download?id=$fileId'
      '&export=download&confirm=t';
}

/// A shared Drive folder holding Course / Level / Session.pdf.
class DriveFolderLink extends DriveLink {
  final String folderId;
  const DriveFolderLink(this.folderId);
}

class NotDriveLink extends DriveLink {
  const NotDriveLink();
}
