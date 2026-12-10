import 'dart:convert';

enum Stage { learn, find, spell }

/// Completed word identifiers are independent of the presentation catalog.
class GameProgress {
  GameProgress([Iterable<String> words = const []]) : _words = {...words};

  final Set<String> _words;
  Set<String> get words => Set.unmodifiable(_words);
  bool completeWord(String word) => _words.add(word);
  void merge(Iterable<String> words) => _words.addAll(words);

  int score(List<String> level) => level.where(_words.contains).length;
  bool isComplete(List<String> level) => score(level) == level.length;
  bool isUnlocked(List<List<String>> levels, int index) =>
      index >= 0 &&
      index < levels.length &&
      (index == 0 || isComplete(levels[index - 1]));

  LevelSession open(List<List<String>> levels, int index) {
    if (!isUnlocked(levels, index) || levels[index].isEmpty) {
      throw StateError('Level is locked or empty');
    }
    return LevelSession._(this, List.unmodifiable(levels[index]));
  }

  String encode() =>
      jsonEncode({'version': 1, 'words': _words.toList()..sort()});

  /// The legacy album is kept as a backup and merged during migration.
  factory GameProgress.decode(String? encoded, Iterable<String> legacy) {
    if (encoded == null) return GameProgress(legacy);
    final data = jsonDecode(encoded);
    if (data is! Map ||
        data['version'] != 1 ||
        data['words'] is! List ||
        !(data['words'] as List).every((word) => word is String)) {
      throw const FormatException('Unsupported or invalid progress');
    }
    return GameProgress([...legacy, ...(data['words'] as List).cast<String>()]);
  }
}

/// One playthrough. Reopening a completed level starts a replay from word zero.
class LevelSession {
  LevelSession._(this.progress, this.words) {
    final first = words.indexWhere((word) => !progress.words.contains(word));
    _wordIndex = first < 0 ? 0 : first;
  }

  final GameProgress progress;
  final List<String> words;
  late int _wordIndex;
  Stage _stage = Stage.learn;
  bool _wordCompleted = false;
  bool _finished = false;

  int get wordIndex => _wordIndex;
  Stage get stage => _stage;

  String get currentWord => words[wordIndex];

  void startFind() {
    if (stage != Stage.learn || _finished) throw StateError('Invalid stage');
    _stage = Stage.find;
  }

  void startSpell() {
    if (stage != Stage.find || _finished) throw StateError('Invalid stage');
    _stage = Stage.spell;
  }

  bool completeWord() {
    if (stage != Stage.spell || _finished) throw StateError('Invalid stage');
    if (_wordCompleted) return false;
    _wordCompleted = true;
    return progress.completeWord(currentWord);
  }

  /// Returns true when this playthrough has reached its stopping point.
  bool nextWord() {
    if (!_wordCompleted || _finished) throw StateError('Word is not complete');
    if (wordIndex == words.length - 1) {
      _finished = true;
      return true;
    }
    _wordIndex++;
    _stage = Stage.learn;
    _wordCompleted = false;
    return false;
  }
}
