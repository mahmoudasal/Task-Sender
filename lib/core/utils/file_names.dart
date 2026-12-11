final RegExp _pdfExtension = RegExp(r'\.pdf$', caseSensitive: false);
final RegExp _extension = RegExp(r'\.[^./\\]+$');

/// Video formats WhatsApp accepts and the tasks content uses.
const videoExtensions = {'.mp4', '.m4v', '.mov', '.3gp', '.webm'};

/// "Session 3.pdf" → "Session 3".
String withoutPdfExtension(String fileName) =>
    fileName.replaceFirst(_pdfExtension, '');

/// "Task 1.mp4" → "Task 1" (any extension).
String fileStem(String fileName) => fileName.replaceFirst(_extension, '');

/// Lower-case extension including the dot, or '' when there is none.
String fileExtension(String fileName) =>
    _extension.firstMatch(fileName)?[0]?.toLowerCase() ?? '';

bool isPdfFileName(String fileName) => fileExtension(fileName) == '.pdf';

bool isVideoFileName(String fileName) =>
    videoExtensions.contains(fileExtension(fileName));

/// MIME type for files the app shares.
String mimeTypeForFileName(String fileName) =>
    switch (fileExtension(fileName)) {
      '.pdf' => 'application/pdf',
      '.mp4' || '.m4v' => 'video/mp4',
      '.mov' => 'video/quicktime',
      '.3gp' => 'video/3gpp',
      '.webm' => 'video/webm',
      _ => 'application/octet-stream',
    };
