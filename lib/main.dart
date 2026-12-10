import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pronunciation.dart';
import 'catalog.dart';
import 'progress.dart';

void main() => runApp(const MyApp());

const ink = Color(0xff183c32);
const muted = Color(0xff536c60);
const paper = Color(0xfff8f6ed);
const green = Color(0xff267259);
const mint = Color(0xffe6f4ea);
const coral = Color(0xffffd6bd);
const border = Color(0xffe2e8de);

enum Screen { worlds, levels, play, win, album }

const stageNames = ['ببین و گوش کن', 'پیدایش کن', 'کلمه را بساز'];
const stageIcons = [
  Icons.headphones_rounded,
  Icons.touch_app_outlined,
  Icons.abc_rounded,
];

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.playAudio});

  final Future<void> Function(String asset)? playAudio;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Little Lingo | زبان کوچولو',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          scaffoldBackgroundColor: paper,
          colorScheme: ColorScheme.fromSeed(seedColor: green),
          textTheme: ThemeData.light().textTheme.apply(
                bodyColor: ink,
                displayColor: ink,
              ),
          filledButtonTheme: FilledButtonThemeData(
            style: FilledButton.styleFrom(
              backgroundColor: green,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 50),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
            ),
          ),
        ),
        home: Quiz(playAudio: playAudio),
      );
}

class Quiz extends StatefulWidget {
  const Quiz({super.key, this.playAudio});

  final Future<void> Function(String asset)? playAudio;

  @override
  State<Quiz> createState() => _QuizState();
}

class _QuizState extends State<Quiz> {
  static const albumKey = 'little_lingo_album';
  static const progressKey = 'little_lingo_progress';
  static const mutedKey = 'little_lingo_mute_pronunciation';
  static const motionKey = 'little_lingo_reduce_motion';
  static const celebrationKey = 'little_lingo_celebrations';
  static const wordsPerRound = 3;
  final random = Random();
  final progress = GameProgress();
  Set<String> get collected => progress.words;
  LevelSession? session;
  Future<void> pendingSave = Future.value();
  bool storageReady = false;
  bool storageWritable = true;
  final letters = <String>[];
  final picks = <int>[];
  final player = Pronunciation();
  SharedPreferences? preferences;
  int get animalIndex => session?.wordIndex ?? 0;
  int audioRequest = 0;
  Stage get stage => session?.stage ?? Stage.learn;
  late List<WordCard> options;
  WordCard? guess;
  bool meaning = false;
  Screen screen = Screen.worlds;
  World world = World.animals;
  World albumWorld = World.animals;
  int level = 0;
  bool celebrating = false;
  int celebrationId = 0;
  String feedback = '';
  int roundStart = 0;
  bool pronunciationMuted = false;
  bool reducedMotion = false;
  bool celebrationsEnabled = true;
  bool visualPractice = false;
  bool showOfflineActivity = false;

  bool get motionOff =>
      reducedMotion || MediaQuery.of(context).disableAnimations;

  bool get atRoundBreak =>
      animalIndex < words.length - 1 &&
      animalIndex - roundStart + 1 == wordsPerRound;

  List<WordCard> get words => world.levels[level];
  WordCard get animal => words[animalIndex];

  List<List<String>> levelWords(World category) => category.levels
      .map((level) => level.map((card) => card.word).toList())
      .toList();

  int score(World category, int index) =>
      progress.score(levelWords(category)[index]);
  bool complete(World category, int index) =>
      progress.isComplete(levelWords(category)[index]);
  bool unlocked(World category, int index) =>
      progress.isUnlocked(levelWords(category), index);

  void show(Screen next) => setState(() {
        if (next == Screen.album) albumWorld = world;
        screen = next;
      });

  void openLevel(int index) {
    if (!storageReady || !unlocked(world, index)) return;
    setState(() {
      level = index;
      session = progress.open(levelWords(world), index);
      roundStart = animalIndex;
      prepareRound();
      screen = Screen.play;
    });
  }

  void nextWord() {
    setState(() {
      if (session!.nextWord()) {
        screen = Screen.win;
      } else {
        if (animalIndex - roundStart == wordsPerRound) roundStart = animalIndex;
        prepareRound();
      }
    });
  }

  void stopForNow() {
    stopAudio();
    show(Screen.levels);
  }

  void stopAudio() {
    if (audioRequest == 0) return;
    audioRequest++;
    if (widget.playAudio == null) unawaited(stopPlayer());
  }

  Future<void> stopPlayer() async {
    try {
      await player.dispose();
    } catch (_) {
      // Playback may already have stopped or be unavailable on this device.
    }
  }

  void celebrate() {
    celebrating = true;
    celebrationId++;
  }

  bool get spelled => picks.map((i) => letters[i]).join() == animal.word;
  bool get correctChoice => guess == animal;

  @override
  void initState() {
    super.initState();
    restoreAlbum();
  }

  Future<void> restoreAlbum() async {
    try {
      final store = await SharedPreferences.getInstance();
      if (!mounted) return;
      preferences = store;
      pronunciationMuted = store.getBool(mutedKey) ?? false;
      reducedMotion = store.getBool(motionKey) ?? false;
      celebrationsEnabled = store.getBool(celebrationKey) ?? true;
      final legacy = store.getStringList(albumKey) ?? <String>[];
      try {
        final restored = GameProgress.decode(
          store.getString(progressKey),
          legacy,
        );
        setState(() {
          progress.merge(restored.words);
          storageReady = true;
        });
        await saveAlbum();
      } on FormatException {
        // Keep the old album visible, but never overwrite a newer save.
        setState(() {
          progress.merge(legacy);
          storageWritable = false;
          storageReady = true;
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        storageWritable = false;
        storageReady = true;
      });
    }
  }

  Future<void> saveAlbum() {
    if (!storageReady || !storageWritable || preferences == null) {
      return Future.value();
    }
    final encoded = progress.encode();
    final legacy = progress.words.toList()..sort();
    pendingSave = pendingSave.then((_) async {
      try {
        await preferences!.setString(progressKey, encoded);
        await preferences!.setStringList(albumKey, legacy);
      } catch (_) {
        // The current album remains available if storage is disabled.
      }
    });
    return pendingSave;
  }

  void prepareRound() {
    final distractors = words.where((item) => item != animal).toList()
      ..shuffle(random);
    options = [animal, ...distractors.take(2)]..shuffle(random);
    letters
      ..clear()
      ..addAll(animal.word.split(''))
      ..shuffle(random);
    picks.clear();
    guess = null;
    meaning = false;
    visualPractice = false;
    showOfflineActivity = false;
    feedback = '';
    celebrating = false;
  }

  Future<void> speak(WordCard item, {bool prompt = false}) async {
    if (pronunciationMuted) return;
    final request = ++audioRequest;
    final asset = item.sound(prompt);
    try {
      final override = widget.playAudio;
      if (override != null) {
        await override(asset);
        return;
      }
      await player.play(asset);
    } catch (_) {
      if (mounted && request == audioRequest) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('صدا پخش نشد. دوباره امتحان کن.')),
        );
      }
    }
  }

  void findAnimal() {
    setState(() {
      session!.startFind();
      visualPractice = pronunciationMuted;
      celebrating = false;
      feedback = '';
    });
    if (!visualPractice) unawaited(speak(animal, prompt: true));
  }

  void pickAnimal(WordCard choice) {
    if (correctChoice) return;
    setState(() {
      guess = choice;
      if (correctChoice) celebrate();
      feedback = correctChoice
          ? 'آفرین! درست پیداش کردی.'
          : visualPractice
              ? 'به واژه نگاه کن و دوباره امتحان کن.'
              : 'دوباره گوش کن و امتحان کن.';
    });
    if (correctChoice && !visualPractice) unawaited(speak(animal));
  }

  void pickLetter(int index) {
    if (spelled || picks.contains(index)) return;
    if (letters[index] != animal.word[picks.length]) {
      setState(() => feedback = 'یک بار دیگر امتحان کن.');
      return;
    }
    setState(() {
      picks.add(index);
      feedback = '';
      if (spelled) {
        celebrate();
        final unlocked = session!.completeWord();
        feedback = unlocked
            ? 'آفرین! کارت تازه به آلبومت اضافه شد.'
            : 'آفرین! کلمه را درست ساختی.';
      }
    });
    if (spelled) {
      unawaited(saveAlbum());
      unawaited(speak(animal));
    }
  }

  @override
  void dispose() {
    if (widget.playAudio == null && audioRequest > 0) {
      unawaited(stopPlayer());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => WillPopScope(
      onWillPop: () async {
        switch (screen) {
          case Screen.worlds:
            return true;
          case Screen.levels:
          case Screen.album:
            show(Screen.worlds);
            break;
          case Screen.play:
          case Screen.win:
            show(Screen.levels);
            break;
        }
        return false;
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              header(),
              Expanded(
                child: SingleChildScrollView(
                  key: ValueKey('${screen.name}-$animalIndex'),
                  padding: const EdgeInsets.fromLTRB(20, 32, 20, 36),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1120),
                      child: motionOff
                          ? screenContent()
                          : reveal(ValueKey(screen), screenContent()),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ));

  Widget header() => Material(
        color: Colors.white,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1160),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
              child: LayoutBuilder(builder: (context, bounds) {
                final brand = Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 43,
                      height: 43,
                      decoration: BoxDecoration(
                        color: green,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.pets_rounded,
                          color: Colors.white, size: 23),
                    ),
                    const SizedBox(width: 10),
                    const Flexible(
                      child: Text('Little Lingo',
                          style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -1)),
                    ),
                  ],
                );
                final actions = Wrap(
                  spacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    nav('بازی', Icons.sports_esports_outlined,
                        screen != Screen.album, () => show(Screen.worlds)),
                    nav('آلبوم', Icons.auto_stories_outlined,
                        screen == Screen.album, () => show(Screen.album)),
                    IconButton(
                      tooltip: 'تنظیمات صدا و حرکت',
                      icon: const Icon(Icons.settings_outlined),
                      onPressed: storageReady ? openSettings : null,
                    ),
                  ],
                );
                final compact = bounds.maxWidth < 430 ||
                    MediaQuery.of(context).textScaleFactor > 1.4;
                return compact
                    ? Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [brand, actions])
                    : Row(children: [Expanded(child: brand), actions]);
              }),
            ),
          ),
        ),
      );

  Future<void> openSettings() async {
    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, updateDialog) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('تنظیمات بازی'),
            scrollable: true,
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SwitchListTile(
                  title: const Text('صدای تلفظ'),
                  value: !pronunciationMuted,
                  onChanged: (enabled) {
                    setState(() {
                      pronunciationMuted = !enabled;
                      if (!enabled &&
                          screen == Screen.play &&
                          stage == Stage.find &&
                          guess == null) {
                        visualPractice = true;
                      }
                    });
                    if (!enabled) stopAudio();
                    updateDialog(() {});
                    unawaited(saveSetting(mutedKey, !enabled));
                  },
                ),
                SwitchListTile(
                  title: const Text('حرکت کمتر'),
                  value: reducedMotion,
                  onChanged: (enabled) {
                    setState(() => reducedMotion = enabled);
                    updateDialog(() {});
                    unawaited(saveSetting(motionKey, enabled));
                  },
                ),
                SwitchListTile(
                  title: const Text('جلوه‌های جشن'),
                  value: celebrationsEnabled,
                  onChanged: (enabled) {
                    setState(() => celebrationsEnabled = enabled);
                    updateDialog(() {});
                    unawaited(saveSetting(celebrationKey, enabled));
                  },
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('بستن'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> saveSetting(String key, bool value) async {
    try {
      await preferences?.setBool(key, value);
    } catch (_) {
      // Keep the setting active for this session if storage is unavailable.
    }
  }

  Widget nav(String label, IconData icon, bool selected, VoidCallback action) =>
      TextButton.icon(
        onPressed: action,
        style: TextButton.styleFrom(
          foregroundColor: ink,
          backgroundColor: selected ? mint : null,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        ),
        icon: Icon(icon, size: 18),
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      );

  Widget screenContent() {
    switch (screen) {
      case Screen.worlds:
        return worlds();
      case Screen.levels:
        return levelMap();
      case Screen.play:
        return lesson();
      case Screen.win:
        return victory();
      case Screen.album:
        return album();
    }
  }

  Widget worlds() => Directionality(
        textDirection: TextDirection.rtl,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xff183c5b), Color(0xff216950)],
                  begin: Alignment.bottomLeft,
                  end: Alignment.topRight,
                ),
                borderRadius: BorderRadius.circular(33),
              ),
              child: Stack(
                children: [
                  const Positioned(
                    top: 24,
                    left: 32,
                    child: Icon(Icons.auto_awesome,
                        size: 72, color: Color(0x44fff2ab)),
                  ),
                  const Positioned(
                    bottom: 14,
                    left: 112,
                    child: Icon(Icons.star_rounded,
                        size: 35, color: Color(0x55ffe193)),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(27),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text('ماجراجویی واژه‌ها',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 36,
                                height: 1.3,
                                fontWeight: FontWeight.w900)),
                        SizedBox(height: 8),
                        Text(
                            'یک دنیا انتخاب کن و با تصویر و صدا انگلیسی بازی کن!',
                            style: TextStyle(
                                color: Color(0xffe6f4ea),
                                fontSize: 16,
                                height: 1.7)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            LayoutBuilder(builder: (context, bounds) {
              final columns = bounds.maxWidth >= 630 ? 2 : 1;
              final width = (bounds.maxWidth - (columns - 1) * 16) / columns;
              return Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  for (final category in World.values)
                    SizedBox(
                        width: width,
                        child: GameTile(
                          key: ValueKey('world-${category.name}'),
                          onTap: () => setState(() {
                            world = category;
                            screen = Screen.levels;
                          }),
                          color: category == World.animals
                              ? const Color(0xffe0f6e8)
                              : const Color(0xffffebd8),
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(19),
                                  child: Row(
                                    children: [
                                      for (final card in [
                                        category.levels[0][0],
                                        category.levels[0][1]
                                      ])
                                        Expanded(
                                            child: AspectRatio(
                                          aspectRatio: 1.12,
                                          child: Image.asset(card.image,
                                              fit: BoxFit.cover),
                                        )),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 15),
                                Row(children: [
                                  Icon(category.icon,
                                      color: category.accent, size: 28),
                                  const SizedBox(width: 8),
                                  Expanded(
                                      child: Text(category.label,
                                          style: const TextStyle(
                                              fontSize: 25,
                                              fontWeight: FontWeight.w900))),
                                  const Icon(Icons.arrow_forward_rounded),
                                ]),
                                Text(
                                    '${persian(category.levels.length)} سطح · ${persian(category.levels.expand((items) => items).length)} واژه',
                                    style: const TextStyle(
                                        color: muted, height: 1.7)),
                              ],
                            ),
                          ),
                        )),
                ],
              );
            }),
          ],
        ),
      );

  Widget levelMap() => Directionality(
        textDirection: TextDirection.rtl,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            backButton('انتخاب دنیا', () => show(Screen.worlds)),
            const SizedBox(height: 12),
            Text(world.title,
                style:
                    const TextStyle(fontSize: 32, fontWeight: FontWeight.w900)),
            const Text(
                'هر سطح ۶ واژه دارد. یکی را کامل کن تا سطح بعدی باز شود.',
                style: TextStyle(color: muted, height: 1.8)),
            const SizedBox(height: 20),
            LayoutBuilder(builder: (context, bounds) {
              final columns = bounds.maxWidth >= 940
                  ? 5
                  : bounds.maxWidth >= 600
                      ? 3
                      : 2;
              final width = (bounds.maxWidth - (columns - 1) * 12) / columns;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (var index = 0; index < world.levels.length; index++)
                    SizedBox(width: width, child: levelTile(index)),
                ],
              );
            }),
          ],
        ),
      );

  Widget levelTile(int index) {
    final category = world;
    final canPlay = storageReady && unlocked(category, index);
    final finished = complete(category, index);
    final pack = category.levels[index];
    return GameTile(
      key: ValueKey('level-$index'),
      onTap: canPlay ? () => openLevel(index) : null,
      color: canPlay ? Colors.white : const Color(0xffeceae4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
                aspectRatio: 1,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Opacity(
                        opacity: canPlay ? 1 : 0.53,
                        child: art(pack.first, null)),
                    if (!canPlay)
                      const Center(
                          child: CircleAvatar(
                        backgroundColor: Colors.white,
                        radius: 22,
                        child: Icon(Icons.lock_rounded, color: muted, size: 23),
                      )),
                  ],
                )),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                  child: Text('سطح ${persian(index + 1)}',
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w900))),
              if (finished)
                const Icon(Icons.star_rounded, color: Color(0xffa45f14)),
            ]),
            Text(
                '${persian(score(category, index))} از ${persian(pack.length)} واژه',
                style: const TextStyle(color: muted, height: 1.6)),
          ],
        ),
      ),
    );
  }

  Widget backButton(String title, VoidCallback action) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          onPressed: action,
          icon: const Icon(Icons.arrow_back_rounded),
          label: Text(title),
        ),
      );

  Widget levelProgress() => Row(
        children: [
          for (var index = 0; index < words.length; index++)
            Expanded(
              child: AnimatedContainer(
                duration: motionOff
                    ? Duration.zero
                    : const Duration(milliseconds: 300),
                height: 9,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  color: collected.contains(words[index].word)
                      ? world.accent
                      : index == animalIndex
                          ? coral
                          : paper,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
        ],
      );

  Widget victory() => Directionality(
        textDirection: TextDirection.rtl,
        child: panel(
          color: const Color(0xffffefcf),
          child: Column(
            children: [
              if (celebrationsEnabled) celebration(size: 118),
              Text('سطح ${persian(level + 1)} کامل شد!',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 30, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              Text(
                  level + 1 < world.levels.length
                      ? 'آفرین! شش واژه را تمرین کردی و سطح بعدی باز شد.'
                      : 'آفرین! همهٔ سطح‌های این دنیا را تمام کردی.',
                  textAlign: TextAlign.center),
              const SizedBox(height: 18),
              stoppingActions(
                level + 1 < world.levels.length
                    ? () => openLevel(level + 1)
                    : () => show(Screen.worlds),
              ),
            ],
          ),
        ),
      );

  Widget celebration({required double size}) => motionOff
      ? Icon(Icons.star_rounded,
          size: size * 0.62, color: const Color(0xffde9a22))
      : Celebration(key: ValueKey(celebrationId), size: size);

  Widget stoppingActions(VoidCallback onContinue) => Column(
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              FilledButton(
                  onPressed: stopForNow, child: const Text('فعلاً تمام')),
              OutlinedButton(
                  onPressed: onContinue, child: const Text('ادامهٔ بازی')),
            ],
          ),
          TextButton(
            onPressed: () =>
                setState(() => showOfflineActivity = !showOfflineActivity),
            child: Text(showOfflineActivity
                ? 'بستن پیشنهاد'
                : 'پیشنهاد بازی بدون صفحه'),
          ),
          if (showOfflineActivity)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(world == World.fruits
                  ? 'با یک بزرگ‌تر یک میوه پیدا کن و اسم انگلیسی‌اش را بگو.'
                  : 'با یک بزرگ‌تر صدای یک حیوان را تقلید کن و اسم انگلیسی‌اش را بگو.'),
            ),
        ],
      );

  Widget lesson() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Directionality(
            textDirection: TextDirection.rtl,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                backButton('نقشهٔ سطح‌ها', () => show(Screen.levels)),
                Text('${world.label} · سطح ${persian(level + 1)}',
                    style: const TextStyle(
                        fontSize: 28, fontWeight: FontWeight.w900)),
              ],
            ),
          ),
          const SizedBox(height: 25),
          LayoutBuilder(builder: (context, constraints) {
            final wide = constraints.maxWidth >= 820;
            final area = playground();
            return wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 285, child: sidebar()),
                      const SizedBox(width: 22),
                      Expanded(child: area),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [area, const SizedBox(height: 18), sidebar()],
                  );
          }),
        ],
      );

  Widget playground() => panel(
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                runSpacing: 8,
                children: [
                  chip(stageNames[stage.index], stageIcons[stage.index], mint,
                      green),
                  Text(
                      'واژهٔ ${persian(animalIndex + 1)} از ${persian(words.length)}',
                      style: const TextStyle(
                          color: muted, fontWeight: FontWeight.w700)),
                ],
              ),
              const SizedBox(height: 16),
              levelProgress(),
              const SizedBox(height: 17),
              AnimatedSwitcher(
                duration: motionOff
                    ? Duration.zero
                    : const Duration(milliseconds: 320),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position:
                        Tween(begin: const Offset(0.06, 0), end: Offset.zero)
                            .animate(animation),
                    child: child,
                  ),
                ),
                child: KeyedSubtree(
                    key: ValueKey('${stage.name}-$animalIndex'),
                    child: switchStage()),
              ),
            ],
          ),
        ),
      );

  Widget switchStage() {
    switch (stage) {
      case Stage.learn:
        return learn();
      case Stage.find:
        return find();
      case Stage.spell:
        return spell();
    }
  }

  Widget learn() => LayoutBuilder(builder: (context, constraints) {
        final wide = constraints.maxWidth > 505;
        final picture = Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: wide ? 300 : 230),
            child: AspectRatio(aspectRatio: 1, child: art(animal, null)),
          ),
        );
        final copy = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('اسمش به انگلیسی چیه؟',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 21)),
            FittedBox(
              alignment: AlignmentDirectional.centerStart,
              fit: BoxFit.scaleDown,
              child: Text(animal.word,
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                      fontSize: 52,
                      height: 1.16,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -2)),
            ),
            const SizedBox(height: 13),
            FilledButton.icon(
              onPressed: pronunciationMuted ? null : () => speak(animal),
              icon: const Icon(Icons.volume_up_rounded),
              label: const Text('تلفظ را بشنو'),
            ),
            TextButton(
              onPressed: () => setState(() => meaning = !meaning),
              child: Text(meaning ? animal.meaning : 'معنی فارسی'),
            ),
          ],
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (wide)
              Row(children: [
                Expanded(flex: 5, child: picture),
                const SizedBox(width: 24),
                Expanded(flex: 4, child: copy),
              ])
            else ...[picture, const SizedBox(height: 14), copy],
            const SizedBox(height: 20),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FilledButton.icon(
                key: const Key('go-find'),
                onPressed: findAnimal,
                icon: const Icon(Icons.arrow_back_rounded),
                label: const Text('بریم پیداش کنیم'),
                style: FilledButton.styleFrom(
                    backgroundColor: coral, foregroundColor: ink),
              ),
            ),
          ],
        );
      });

  Widget find() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
              visualPractice
                  ? 'تمرین دیداری · واژه را بخوان و تصویرش را پیدا کن.'
                  : 'به صدا گوش کن و تصویر درست را بزن.',
              style:
                  const TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          if (visualPractice)
            Text(animal.word,
                key: const Key('visual-target'),
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 28, fontWeight: FontWeight.w900))
          else
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.icon(
                onPressed: pronunciationMuted
                    ? null
                    : () => speak(animal, prompt: true),
                icon: const Icon(Icons.volume_up_rounded),
                label: const Text('دوباره گوش کن'),
              ),
            ),
          if (!correctChoice && (!visualPractice || !pronunciationMuted))
            TextButton(
              onPressed: () {
                final showWord = !visualPractice;
                if (showWord) stopAudio();
                setState(() {
                  visualPractice = showWord;
                  guess = null;
                  feedback = '';
                });
                if (!showWord) unawaited(speak(animal, prompt: true));
              },
              child: Text(visualPractice
                  ? 'بازگشت به تمرین شنیداری'
                  : 'تمرین دیداری بدون صدا'),
            ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final choice in options)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Column(
                      children: [
                        Semantics(
                          button: true,
                          label: 'تصویر ${choice.meaning}',
                          enabled: !correctChoice,
                          selected: guess == choice,
                          child: InkWell(
                            key: ValueKey('choice-${choice.word}'),
                            borderRadius: BorderRadius.circular(17),
                            onTap:
                                correctChoice ? null : () => pickAnimal(choice),
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(17),
                                border: Border.all(
                                  color: guess != choice
                                      ? Colors.transparent
                                      : correctChoice
                                          ? green
                                          : const Color(0xffcf7043),
                                  width: 2,
                                ),
                              ),
                              child: AspectRatio(
                                aspectRatio: 1,
                                child: art(choice, null),
                              ),
                            ),
                          ),
                        ),
                        if (guess == choice)
                          Icon(
                              correctChoice
                                  ? Icons.check_circle
                                  : Icons.refresh,
                              color: correctChoice
                                  ? green
                                  : const Color(0xffa6532d)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          status(),
          if (correctChoice)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FilledButton(
                key: const Key('go-spell'),
                onPressed: () => setState(() {
                  feedback = '';
                  celebrating = false;
                  session!.startSpell();
                }),
                child: const Text('بریم کلمه را بسازیم'),
              ),
            ),
        ],
      );

  Widget spell() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('حرف‌ها را به ترتیب بزن.',
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          Center(child: SizedBox(width: 145, child: art(animal, 112))),
          Center(
            child: TextButton.icon(
              onPressed: pronunciationMuted ? null : () => speak(animal),
              icon: const Icon(Icons.volume_up_rounded),
              label: const Text('تلفظ را بشنو'),
            ),
          ),
          LayoutBuilder(builder: (context, constraints) {
            final width =
                min(45.0, constraints.maxWidth / animal.word.length - 4);
            return Wrap(
              alignment: WrapAlignment.center,
              spacing: 4,
              textDirection: TextDirection.ltr,
              children: [
                for (var i = 0; i < animal.word.length; i++)
                  Container(
                    width: width,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i < picks.length ? mint : paper,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: border),
                    ),
                    child: Text(i < picks.length ? letters[picks[i]] : '',
                        style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: min(22.0, width * 0.8))),
                  ),
              ],
            );
          }),
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.center,
            textDirection: TextDirection.ltr,
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < letters.length; i++)
                FilledButton(
                  key: ValueKey('letter-$i'),
                  onPressed: picks.contains(i) ? null : () => pickLetter(i),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(40, 42),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    backgroundColor: coral,
                    foregroundColor: ink,
                  ),
                  child: Text(letters[i],
                      style: const TextStyle(
                          fontSize: 21, fontWeight: FontWeight.w900)),
                ),
            ],
          ),
          status(),
          if (!spelled)
            Center(
              child: TextButton.icon(
                onPressed: () {
                  final next = animal.word[picks.length];
                  final index = List.generate(letters.length, (i) => i)
                      .firstWhere(
                          (i) => letters[i] == next && !picks.contains(i));
                  pickLetter(index);
                },
                icon: const Icon(Icons.lightbulb_outline),
                label: const Text('راهنما'),
              ),
            )
          else if (atRoundBreak) ...[
            const Text('دور کوتاه کامل شد!', textAlign: TextAlign.center),
            stoppingActions(nextWord),
          ] else
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FilledButton(
                onPressed: nextWord,
                child: Text(animalIndex == words.length - 1
                    ? 'پایان سطح'
                    : 'واژهٔ بعدی'),
              ),
            ),
        ],
      );

  Widget status() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Semantics(
          liveRegion: true,
          child: Column(
            children: [
              if (celebrating && celebrationsEnabled) celebration(size: 58),
              Text(feedback,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, color: green)),
            ],
          ),
        ),
      );

  Widget sidebar() => Directionality(
        textDirection: TextDirection.rtl,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('مسیر یادگیری',
                      style:
                          TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 12),
                  for (var i = 0; i < stageNames.length; i++)
                    Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: i == stage.index ? mint : null,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 16,
                            backgroundColor: i == stage.index ? green : paper,
                            child: Icon(
                                i < stage.index
                                    ? Icons.check_rounded
                                    : stageIcons[i],
                                size: 17,
                                color: i == stage.index ? Colors.white : green),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                              child: Text(stageNames[i],
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700))),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            panel(
              color: const Color(0xffffedda),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.auto_stories_rounded, color: ink),
                  const SizedBox(height: 8),
                  const Text('آلبوم من',
                      style:
                          TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
                  Text(
                      '${persian(score(world, level))} از ${persian(words.length)} کارت این سطح',
                      style: const TextStyle(color: muted, height: 1.6)),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      minHeight: 8,
                      value: score(world, level) / words.length,
                      backgroundColor: Colors.white70,
                      color: green,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: () => show(Screen.album),
                    child: const Text('آلبوم را باز کن'),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget album() => Directionality(
        textDirection: TextDirection.rtl,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('آلبوم من',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 32)),
            Text(
              collected.isEmpty
                  ? 'اولین کلمه را کامل کن تا کارت آن به آلبوم اضافه شود.'
                  : 'برای مرور واژه و شنیدن تلفظ، کارت را بزن.',
              style: const TextStyle(color: muted, fontSize: 16, height: 1.8),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              children: [
                for (final category in World.values)
                  ChoiceChip(
                      label: Text(category.label),
                      selected: albumWorld == category,
                      onSelected: (_) => setState(() => albumWorld = category)),
              ],
            ),
            const SizedBox(height: 14),
            LayoutBuilder(builder: (context, constraints) {
              final columns = constraints.maxWidth >= 660 ? 3 : 2;
              final width =
                  (constraints.maxWidth - (columns - 1) * 12) / columns;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final item in albumWorld.levels.expand((items) => items))
                    SizedBox(width: width, child: albumCard(item)),
                ],
              );
            }),
          ],
        ),
      );

  Widget albumCard(WordCard item) {
    final unlocked = collected.contains(item.word);
    return panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (unlocked)
            InkWell(
              onTap: pronunciationMuted ? null : () => speak(item),
              borderRadius: BorderRadius.circular(16),
              child: AspectRatio(aspectRatio: 1.2, child: art(item, null)),
            )
          else
            AspectRatio(
              aspectRatio: 1.2,
              child: DecoratedBox(
                decoration: BoxDecoration(
                    color: paper, borderRadius: BorderRadius.circular(16)),
                child: const Icon(Icons.lock_outline_rounded,
                    color: muted, size: 28),
              ),
            ),
          if (unlocked) ...[
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: pronunciationMuted ? null : () => speak(item),
              icon: const Icon(Icons.volume_up_rounded, size: 20),
              label: Text(item.word, textDirection: TextDirection.ltr),
            ),
            Text(item.meaning, textAlign: TextAlign.center),
          ],
        ],
      ),
    );
  }
}

Widget reveal(Key key, Widget child) => TweenAnimationBuilder<double>(
      key: key,
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
            offset: Offset(0, 15 * (1 - value)), child: child),
      ),
    );

class GameTile extends StatelessWidget {
  const GameTile(
      {super.key, required this.child, required this.color, this.onTap});

  final Widget child;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: color,
        elevation: onTap == null ? 0 : 3,
        shadowColor: const Color(0x40254a39),
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: child),
      );
}

class Celebration extends StatelessWidget {
  const Celebration({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        excludeSemantics: true,
        child: SizedBox(
          width: size,
          height: size,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 800),
            curve: Curves.easeOutCubic,
            builder: (context, value, child) => Stack(
              alignment: Alignment.center,
              children: [
                for (var i = 0; i < 7; i++)
                  Transform.translate(
                    offset:
                        Offset.fromDirection(i * pi / 3.5, size * 0.39 * value),
                    child: Opacity(
                      opacity: 1 - value * 0.60,
                      child: Icon(Icons.auto_awesome,
                          size: size * 0.15,
                          color: [
                            green,
                            const Color(0xffbd663c),
                            const Color(0xffa86c14)
                          ][i % 3]),
                    ),
                  ),
                Transform.rotate(
                  angle: (1 - value) * -0.5,
                  child: Transform.scale(
                      scale: 0.4 + value * 0.6,
                      child: Icon(Icons.star_rounded,
                          size: size * 0.62, color: const Color(0xffde9a22))),
                ),
              ],
            ),
          ),
        ),
      );
}

String persian(int number) => number
    .toString()
    .split('')
    .map((digit) => '۰۱۲۳۴۵۶۷۸۹'[int.parse(digit)])
    .join();

Widget art(WordCard item, double? height) => ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: ColoredBox(
        color: item.color,
        child: Image.asset(item.image,
            height: height,
            width: double.infinity,
            fit: height == null ? BoxFit.cover : BoxFit.contain,
            excludeFromSemantics: true),
      ),
    );

Widget panel({required Widget child, Color color = Colors.white}) => Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: border),
        boxShadow: const [
          BoxShadow(
              color: Color(0x0b254739), blurRadius: 16, offset: Offset(0, 5)),
        ],
      ),
      child: child,
    );

Widget chip(String label, IconData icon, Color background, Color foreground) =>
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
          color: background, borderRadius: BorderRadius.circular(30)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: foreground),
          const SizedBox(width: 6),
          Flexible(
              child: Text(label,
                  style: TextStyle(
                      color: foreground, fontWeight: FontWeight.w800))),
        ],
      ),
    );
