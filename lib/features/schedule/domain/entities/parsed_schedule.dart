import 'group.dart';

/// Result of parsing the schedule sheet: each instructor's regular groups.
class ParsedSchedule {
  /// Instructor display name → groups from their first (regular) grid,
  /// in sheet order of appearance.
  final Map<String, List<Group>> groupsByInstructor;

  const ParsedSchedule(this.groupsByInstructor);

  List<String> get instructors => groupsByInstructor.keys.toList();

  /// Case/whitespace-insensitive lookup.
  List<Group>? groupsFor(String instructor) {
    final wanted = normalizeName(instructor);
    for (final entry in groupsByInstructor.entries) {
      if (normalizeName(entry.key) == wanted) return entry.value;
    }
    return null;
  }

  static String normalizeName(String name) =>
      name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
}
