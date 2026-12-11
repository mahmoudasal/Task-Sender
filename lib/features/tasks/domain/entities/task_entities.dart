import '../../../../core/utils/file_names.dart';

/// A folder or file inside the tasks root (SAF document id + display name).
class FolderItem {
  final String id;
  final String name;

  /// Files sent together with this one: for a session PDF, a video with the
  /// same name next to it ("Task 1.pdf" + "Task 1.mp4"). Empty for folders.
  final List<FolderItem> attachments;

  const FolderItem({
    required this.id,
    required this.name,
    this.attachments = const [],
  });

  bool get hasVideo => attachments.any((a) => isVideoFileName(a.name));

  @override
  bool operator ==(Object other) =>
      other is FolderItem && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);
}

/// A chosen session PDF: Root / course / level / session.pdf, plus any
/// companion files (e.g. the Scratch task video).
class TaskFile {
  final FolderItem course;
  final FolderItem level;
  final FolderItem session;

  const TaskFile({
    required this.course,
    required this.level,
    required this.session,
  });

  String get fileName => session.name;

  /// File name without the ".pdf" extension, e.g. "Session 3".
  String get sessionName => withoutPdfExtension(fileName);

  String get relativePath => '${course.name}/${level.name}/${session.name}';

  /// Everything to send, PDF first.
  List<FolderItem> get filesToSend => [session, ...session.attachments];
}
