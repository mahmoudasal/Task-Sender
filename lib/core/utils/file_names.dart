final RegExp _pdfExtension = RegExp(r'\.pdf$', caseSensitive: false);

/// "Session 3.pdf" → "Session 3".
String withoutPdfExtension(String fileName) =>
    fileName.replaceFirst(_pdfExtension, '');
