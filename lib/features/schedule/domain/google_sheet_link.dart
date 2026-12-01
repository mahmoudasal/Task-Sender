/// Turns a Google Sheets link as copied from the browser or the Sheets app
/// into a URL that downloads the whole workbook as .xlsx.
///
/// Accepted:
/// * `https://docs.google.com/spreadsheets/d/<id>/edit?usp=sharing#gid=0`
/// * `https://docs.google.com/spreadsheets/d/<id>` (any suffix)
/// * "Publish to web" links: `https://docs.google.com/spreadsheets/d/e/<id>/pubhtml`
///
/// Returns `null` when [input] is not a Google Sheets link.
String? googleSheetExportUrl(String input) {
  final text = input.trim();
  final uri = Uri.tryParse(text);
  if (uri == null || !uri.host.endsWith('docs.google.com')) return null;

  final published = RegExp(r'/spreadsheets/d/e/([A-Za-z0-9_-]{10,})')
      .firstMatch(uri.path);
  if (published != null) {
    return 'https://docs.google.com/spreadsheets/d/e/'
        '${published[1]}/pub?output=xlsx';
  }

  final shared = RegExp(r'/spreadsheets/d/([A-Za-z0-9_-]{20,})')
      .firstMatch(uri.path);
  if (shared != null) {
    return 'https://docs.google.com/spreadsheets/d/${shared[1]}/export?format=xlsx';
  }
  return null;
}

/// True when an online schedule last downloaded at [lastUpdated] should be
/// refreshed: it never was, or it was before today (local time).
bool isScheduleStale(DateTime? lastUpdated, DateTime now) {
  if (lastUpdated == null) return true;
  return lastUpdated.year != now.year ||
      lastUpdated.month != now.month ||
      lastUpdated.day != now.day;
}
