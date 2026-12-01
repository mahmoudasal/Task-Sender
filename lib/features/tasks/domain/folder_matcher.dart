import '../../../core/utils/course_name.dart';

/// Finds the course folder that best matches a schedule course name.
/// Case-insensitive and tolerant of typos ("Mobil App" → "Mobile App").
abstract final class FolderMatcher {
  /// Minimum similarity (0..1) for a fuzzy match to count.
  static const threshold = 0.6;

  /// Index into [folderNames] of the best match, or `null` if nothing is
  /// similar enough.
  static int? bestMatch(String courseName, List<String> folderNames) {
    final target = normalizeForMatch(courseName);
    if (target.isEmpty) return null;

    int? bestIndex;
    var bestScore = 0.0;
    for (var i = 0; i < folderNames.length; i++) {
      final score = similarity(target, normalizeForMatch(folderNames[i]));
      if (score > bestScore) {
        bestScore = score;
        bestIndex = i;
      }
    }
    return bestScore >= threshold ? bestIndex : null;
  }

  /// Similarity of two normalized names in 0..1.
  static double similarity(String a, String b) {
    if (a.isEmpty || b.isEmpty) return 0;
    if (a == b) return 1;
    final compactA = a.replaceAll(' ', '');
    final compactB = b.replaceAll(' ', '');
    if (compactA == compactB) return 0.98;

    // One is a whole-word prefix/containment of the other
    // ("web" vs "web development").
    final wordsA = a.split(' ').toSet();
    final wordsB = b.split(' ').toSet();
    if (wordsA.containsAll(wordsB) || wordsB.containsAll(wordsA)) {
      final shorter = wordsA.length < wordsB.length ? wordsA : wordsB;
      final longer = wordsA.length < wordsB.length ? wordsB : wordsA;
      return 0.8 + 0.15 * shorter.length / longer.length;
    }

    final distance = _levenshtein(compactA, compactB);
    final maxLen = compactA.length > compactB.length
        ? compactA.length
        : compactB.length;
    final editScore = 1 - distance / maxLen;

    // Token-level fuzzy overlap helps with reordered or partly typo'd words.
    var matched = 0;
    for (final wa in wordsA) {
      if (wordsB.any((wb) => _wordClose(wa, wb))) matched++;
    }
    final tokenScore =
        matched /
        (wordsA.length > wordsB.length ? wordsA.length : wordsB.length);

    return editScore > tokenScore ? editScore : tokenScore * 0.95;
  }

  static bool _wordClose(String a, String b) {
    if (a == b) return true;
    final maxLen = a.length > b.length ? a.length : b.length;
    if (maxLen < 4) return false;
    return _levenshtein(a, b) <= (maxLen >= 7 ? 2 : 1);
  }

  static int _levenshtein(String a, String b) {
    var prev = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final curr = List<int>.filled(b.length + 1, 0)..[0] = i;
      for (var j = 1; j <= b.length; j++) {
        final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        final del = prev[j] + 1;
        final ins = curr[j - 1] + 1;
        final sub = prev[j - 1] + cost;
        curr[j] = del < ins ? (del < sub ? del : sub) : (ins < sub ? ins : sub);
      }
      prev = curr;
    }
    return prev[b.length];
  }
}
