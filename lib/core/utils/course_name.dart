final RegExp _levelToken = RegExp(
  r'\b(?:l|lvl|level)\s*\.?\s*\d+\b',
  caseSensitive: false,
);

/// A level glued to the course word: "webl5", "WEBL2". Requires 3+ letters
/// before the "l" and at most 2 digits, and is skipped for "html5"-style
/// names via [_gluedExceptions].
final RegExp _gluedLevel = RegExp(
  r'\b([a-z]{3,})l(\d{1,2})\b',
  caseSensitive: false,
);
const _gluedExceptions = {'htm', 'htm5'};
final RegExp _noiseWords = RegExp(
  r'\b(?:on\s*-?\s*line|online|offline|pr|private|pravite|privte|privat)\b',
  caseSensitive: false,
);
final RegExp _stray = RegExp(r'[\-_/|,()\[\]]+');
final RegExp _spaces = RegExp(r'\s+');

/// Cleans a raw schedule cell into a course name: drops outdated level
/// tokens ("L1", "l 6", "Level 3") and delivery words ("online", "pr",
/// "private"), then collapses whitespace.
///
/// "Web OnLine L5" → "Web", "Robot l 6" → "Robot", "Mobil App L1" →
/// "Mobil App". Returns the trimmed original if cleaning removes everything.
String cleanCourseName(String raw) {
  final cleaned = raw
      .replaceAllMapped(
        _gluedLevel,
        (m) => _gluedExceptions.contains(m[1]!.toLowerCase()) ? m[0]! : m[1]!,
      )
      .replaceAll(_levelToken, ' ')
      .replaceAll(_noiseWords, ' ')
      .replaceAll(_stray, ' ')
      .replaceAll(_spaces, ' ')
      .trim();
  return cleaned.isEmpty ? raw.trim().replaceAll(_spaces, ' ') : cleaned;
}

/// Lower-case, alphanumeric-only form used for fuzzy comparisons.
String normalizeForMatch(String text) =>
    cleanCourseName(text)
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9؀-ۿ ]'), ' ')
        .replaceAll(_spaces, ' ')
        .trim();
