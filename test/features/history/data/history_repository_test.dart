import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:task_sender/core/db/app_database.dart';
import 'package:task_sender/features/history/data/history_csv.dart';
import 'package:task_sender/features/history/data/history_local_data_source.dart';
import 'package:task_sender/features/history/data/history_repository_impl.dart';
import 'package:task_sender/features/history/domain/entities/history_entry.dart';

HistoryEntry _entry(
  String group,
  String file,
  DateTime at, {
  String course = 'Python',
}) => HistoryEntry(
  groupKey: group,
  course: course,
  level: 'L1',
  sessionFile: file,
  relativePath: '$course/L1/$file',
  caption: 'caption',
  sentAt: at,
);

void main() {
  sqfliteFfiInit();
  late Database db;
  late HistoryRepositoryImpl repo;

  setUp(() async {
    db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    repo = HistoryRepositoryImpl(HistoryLocalDataSource(db));
  });

  tearDown(() => db.close());

  test('add assigns an id', () async {
    final saved = await repo.add(_entry('g1', 'S1.pdf', DateTime(2026, 1, 1)));
    expect(saved.dataOrNull?.id, isNotNull);
  });

  test('getAll returns newest first', () async {
    await repo.add(_entry('g1', 'S1.pdf', DateTime(2026, 1, 1)));
    await repo.add(_entry('g1', 'S2.pdf', DateTime(2026, 1, 8)));
    final all = (await repo.getAll()).dataOrNull!;
    expect(all.map((e) => e.sessionFile), ['S2.pdf', 'S1.pdf']);
  });

  test('getAll filters by group and course', () async {
    await repo.add(_entry('g1', 'S1.pdf', DateTime(2026, 1, 1)));
    await repo.add(_entry('g2', 'S1.pdf', DateTime(2026, 1, 2), course: 'Web'));
    final byGroup = (await repo.getAll(
      filter: const HistoryFilter(groupKey: 'g2'),
    )).dataOrNull!;
    final byCourse = (await repo.getAll(
      filter: const HistoryFilter(course: 'Python'),
    )).dataOrNull!;
    expect(byGroup.single.groupKey, 'g2');
    expect(byCourse.single.groupKey, 'g1');
  });

  test('latestPerGroup keeps only the newest entry per group', () async {
    await repo.add(_entry('g1', 'S1.pdf', DateTime(2026, 1, 1)));
    await repo.add(_entry('g1', 'S2.pdf', DateTime(2026, 1, 8)));
    await repo.add(_entry('g2', 'S5.pdf', DateTime(2026, 1, 3)));
    final latest = (await repo.latestPerGroup()).dataOrNull!;
    expect(latest.length, 2);
    expect(latest['g1']!.sessionFile, 'S2.pdf');
    expect(latest['g2']!.sessionFile, 'S5.pdf');
  });

  test('delete then restore brings back the same entry', () async {
    final saved = (await repo.add(_entry('g1', 'S1.pdf', DateTime(2026, 1, 1))))
        .dataOrNull!;
    await repo.delete(saved.id!);
    expect((await repo.getAll()).dataOrNull, isEmpty);

    await repo.restore(saved);
    final all = (await repo.getAll()).dataOrNull!;
    expect(all.single.id, saved.id);
    expect(all.single.sentAt, saved.sentAt);
  });

  test('CSV quotes fields with commas, quotes and newlines', () {
    final csv = buildHistoryCsv([
      _entry(
        'friday|10:00 AM|Python',
        'S1.pdf',
        DateTime(2026, 1, 1),
      ).withId(1),
    ]);
    final rows = csv.substring(1).split('\r\n');
    expect(
      rows.first,
      'id,group,course,level,session,relative_path,caption,sent_at',
    );
    expect(rows[1], startsWith('1,Python · Fri 10:00 AM,Python,L1,S1.pdf,'));
  });

  test('CSV escapes special characters and formula prefixes', () {
    final entry = HistoryEntry(
      id: 2,
      groupKey: 'g',
      course: '=cmd',
      level: 'L1',
      sessionFile: 'a.pdf',
      relativePath: 'p',
      caption: 'line1\nsaid "hi", ok',
      sentAt: DateTime(2026, 1, 1),
    );
    final csv = buildHistoryCsv([entry]);
    expect(csv, contains("'=cmd"));
    expect(csv, contains('"line1\nsaid ""hi"", ok"'));
  });
}
