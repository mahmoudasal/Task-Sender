final RegExp _chunk = RegExp(r'(\d+)|(\D+)');

/// Compares strings so that embedded numbers sort numerically,
/// e.g. "Session 2" < "Session 10". Case-insensitive.
int naturalCompare(String a, String b) {
  final aParts = _chunk.allMatches(a.toLowerCase()).toList();
  final bParts = _chunk.allMatches(b.toLowerCase()).toList();
  final n = aParts.length < bParts.length ? aParts.length : bParts.length;
  for (var i = 0; i < n; i++) {
    final aNum = aParts[i].group(1);
    final bNum = bParts[i].group(1);
    int cmp;
    if (aNum != null && bNum != null) {
      cmp = BigInt.parse(aNum).compareTo(BigInt.parse(bNum));
      if (cmp == 0) cmp = aNum.length.compareTo(bNum.length);
    } else {
      cmp = aParts[i].group(0)!.compareTo(bParts[i].group(0)!);
    }
    if (cmp != 0) return cmp;
  }
  final lengthCmp = aParts.length.compareTo(bParts.length);
  return lengthCmp != 0 ? lengthCmp : a.compareTo(b);
}
