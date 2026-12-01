import 'package:flutter_test/flutter_test.dart';
import 'package:task_sender/features/tasks/domain/folder_matcher.dart';

void main() {
  const folders = [
    'Mobile App',
    'Python',
    'Robotics',
    'Scratch',
    'Web Development',
  ];

  test('matches exactly, ignoring case', () {
    expect(FolderMatcher.bestMatch('python', folders), 1);
  });

  test('tolerates a typo', () {
    expect(FolderMatcher.bestMatch('Mobil App', folders), 0);
  });

  test('matches a shorter word contained in the folder name', () {
    expect(FolderMatcher.bestMatch('Web', folders), 4);
  });

  test('matches a close prefix-like name', () {
    expect(FolderMatcher.bestMatch('Robot', folders), 2);
  });

  test('ignores level tokens in the course name', () {
    expect(FolderMatcher.bestMatch('Scratch L3', folders), 3);
  });

  test('returns null when nothing is similar', () {
    expect(FolderMatcher.bestMatch('Chemistry', folders), isNull);
  });

  group('real "Discovery Tasks" folder names', () {
    const real = [
      'AI',
      'C++',
      'ESS - Spike Essential',
      'Lego',
      'Mobile App',
      'Python',
      'Robot',
      'Scratch',
      'Spike Prime',
      'Web',
      'Wedo',
    ];
    const expected = {
      'Robot Low': 'Robot',
      'Mobil App': 'Mobile App',
      'MOBIL APP': 'Mobile App',
      'python': 'Python',
      'SCRATCH': 'Scratch',
      'web': 'Web',
      'wedo': 'Wedo',
      'Lego': 'Lego',
      'ESS': 'ESS - Spike Essential',
      'AI': 'AI',
      'Ai': 'AI',
    };
    for (final MapEntry(key: course, value: folder) in expected.entries) {
      test('"$course" → "$folder"', () {
        final i = FolderMatcher.bestMatch(course, real);
        expect(i == null ? null : real[i], folder);
      });
    }

    test('courses without content are not force-matched', () {
      expect(FolderMatcher.bestMatch('icdl', real), isNull);
      expect(FolderMatcher.bestMatch('Cyber', real), isNull);
    });
  });

  test('returns null for empty input or no folders', () {
    expect(FolderMatcher.bestMatch('', folders), isNull);
    expect(FolderMatcher.bestMatch('Python', const []), isNull);
  });
}
