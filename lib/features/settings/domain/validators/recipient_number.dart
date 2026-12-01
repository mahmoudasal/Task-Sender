/// Strips spaces, dashes, brackets and a leading "+" / "00" from a typed
/// phone number so "+20 10-1234 5678" becomes "201012345678".
String normalizeRecipientNumber(String input) {
  var digits = input.replaceAll(RegExp(r'[\s\-().]'), '');
  if (digits.startsWith('+')) digits = digits.substring(1);
  if (digits.startsWith('00')) digits = digits.substring(2);
  return digits;
}

/// Returns an error message, or `null` when [normalized] is a valid
/// international number (digits only, country code first, 10–15 digits).
String? validateRecipientNumber(String normalized) {
  if (normalized.isEmpty) return 'Enter the WhatsApp number.';
  if (!RegExp(r'^\d+$').hasMatch(normalized)) {
    return 'Use digits only, e.g. 201012345678.';
  }
  if (normalized.startsWith('0')) {
    return 'Start with the country code (e.g. 20), not 0.';
  }
  if (normalized.length < 10 || normalized.length > 15) {
    return 'An international number has 10–15 digits.';
  }
  return null;
}
