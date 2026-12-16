import 'package:flutter_test/flutter_test.dart';
import 'package:vit_chennai_student_utility/features/chat/domain/poster_name.dart';

void main() {
  group('posterNameForNewPost', () {
    test('uses the trimmed display name', () {
      expect(posterNameForNewPost('  Asha Rao '), 'Asha Rao');
    });

    test('falls back to Student when the name is missing or blank', () {
      expect(posterNameForNewPost(null), fallbackPosterName);
      expect(posterNameForNewPost('   '), fallbackPosterName);
      expect(fallbackPosterName, 'Student');
    });

    test('caps long names at the rules limit', () {
      final name = posterNameForNewPost('x' * 150);
      expect(name.length, maxPosterNameLength);
    });
  });

  group('displayPosterName', () {
    test('shows a stored name', () {
      expect(displayPosterName('Asha'), 'Asha');
    });

    test('shows Student for empty or missing names', () {
      expect(displayPosterName(''), 'Student');
      expect(displayPosterName(null), 'Student');
    });
  });

  test('readPosterName ignores values that are not strings', () {
    expect(readPosterName(' Asha '), 'Asha');
    expect(readPosterName(null), '');
    expect(readPosterName(42), '');
  });
}
