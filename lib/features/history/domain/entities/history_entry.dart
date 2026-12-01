class HistoryEntry {
  final int? id;
  final String groupKey;
  final String course;
  final String level;
  final String sessionFile;

  /// "Course/Level/Session 3.pdf", relative to the tasks root folder.
  final String relativePath;
  final String caption;
  final DateTime sentAt;

  const HistoryEntry({
    this.id,
    required this.groupKey,
    required this.course,
    required this.level,
    required this.sessionFile,
    required this.relativePath,
    required this.caption,
    required this.sentAt,
  });

  HistoryEntry withId(int id) => HistoryEntry(
    id: id,
    groupKey: groupKey,
    course: course,
    level: level,
    sessionFile: sessionFile,
    relativePath: relativePath,
    caption: caption,
    sentAt: sentAt,
  );
}

/// Optional filters for the history screen. `null` = no filter.
class HistoryFilter {
  final String? groupKey;
  final String? course;

  const HistoryFilter({this.groupKey, this.course});

  static const none = HistoryFilter();

  bool get isEmpty => groupKey == null && course == null;

  bool matches(HistoryEntry e) =>
      (groupKey == null || e.groupKey == groupKey) &&
      (course == null || e.course == course);
}
