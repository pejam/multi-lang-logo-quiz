import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:multi_lang_logo_quiz/progress.dart';

void main() {
  const levels = [
    ['cat', 'dog'],
    ['cow'],
  ];

  void finishWord(LevelSession session) {
    session.startFind();
    session.startSpell();
    session.completeWord();
  }

  test('resumes after restart and unlocks the next level', () {
    final progress = GameProgress();
    final first = progress.open(levels, 0);
    finishWord(first);
    expect(progress.isUnlocked(levels, 1), isFalse);
    final restored = GameProgress.decode(progress.encode(), []);
    final resumed = restored.open(levels, 0);
    expect(resumed.currentWord, 'dog');
    expect(resumed.stage, Stage.learn);
    finishWord(resumed);
    expect(resumed.nextWord(), isTrue);
    expect(restored.isUnlocked(levels, 1), isTrue);
    expect(restored.open(levels, 1).currentWord, 'cow');
  });

  test('replay starts at first word and duplicate completion is harmless', () {
    final progress = GameProgress(['cat', 'dog']);
    final replay = progress.open(levels, 0);
    expect(replay.currentWord, 'cat');
    replay.startFind();
    replay.startSpell();
    expect(replay.completeWord(), isFalse);
    expect(replay.completeWord(), isFalse);
    expect(replay.nextWord(), isFalse);
    expect(replay.currentWord, 'dog');
    expect(progress.score(levels[0]), 2);
  });

  test('rejects invalid transitions and locked levels', () {
    final progress = GameProgress();
    expect(() => progress.open(levels, 1), throwsStateError);
    final session = progress.open(levels, 0);
    expect(session.nextWord, throwsStateError);
    expect(session.startSpell, throwsStateError);
    expect(session.completeWord, throwsStateError);
  });

  test('migrates legacy words and preserves words from both sources', () {
    final migrated = GameProgress.decode(null, ['cat', 'dog', 'cat']);
    expect(migrated.words, {'cat', 'dog'});
    final saved = jsonDecode(migrated.encode()) as Map;
    expect(saved['version'], 1);
    final merged = GameProgress.decode(migrated.encode(), ['cow']);
    expect(merged.words, {'cat', 'dog', 'cow'});
  });

  test('rejects newer and malformed saved data instead of overwriting it', () {
    expect(
      () => GameProgress.decode('{"version":2,"words":[]}', []),
      throwsFormatException,
    );
    expect(
      () => GameProgress.decode('{"version":1,"words":[42]}', []),
      throwsFormatException,
    );
    expect(() => GameProgress.decode('invalid', []), throwsFormatException);
  });
}
