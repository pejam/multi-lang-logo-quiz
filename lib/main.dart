import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pronunciation.dart';

void main() => runApp(const MyApp());

const ink = Color(0xff183c32);
const muted = Color(0xff536c60);
const paper = Color(0xfff8f6ed);
const green = Color(0xff267259);
const mint = Color(0xffe6f4ea);
const coral = Color(0xffffd6bd);
const border = Color(0xffe2e8de);

class Animal {
  const Animal(this.word, this.meaning, this.color);

  final String word;
  final String meaning;
  final Color color;
  String get image => 'assets/quiz/art/$word.jpg';
  String sound(bool prompt) =>
      'assets/quiz/audio/${prompt ? 'find_' : ''}$word.wav';
}

const animals = [
  Animal('cat', 'گربه', Color(0xffc9efda)),
  Animal('dog', 'سگ', Color(0xffdadefa)),
  Animal('rabbit', 'خرگوش', Color(0xffffdfcd)),
  Animal('elephant', 'فیل', Color(0xffcfebfa)),
  Animal('lion', 'شیر', Color(0xfff8ebbb)),
  Animal('fish', 'ماهی', Color(0xffcdf3ed)),
];

enum Stage { learn, find, spell }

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
  final random = Random();
  final collected = <String>{};
  final letters = <String>[];
  final picks = <int>[];
  final player = Pronunciation();
  SharedPreferences? preferences;
  int animalIndex = 0;
  int audioRequest = 0;
  Stage stage = Stage.learn;
  late List<Animal> options;
  Animal? guess;
  bool meaning = false;
  bool albumOpen = false;
  String feedback = '';

  Animal get animal => animals[animalIndex];
  bool get spelled => picks.map((i) => letters[i]).join() == animal.word;
  bool get correctChoice => guess == animal;

  @override
  void initState() {
    super.initState();
    prepareRound();
    restoreAlbum();
  }

  Future<void> restoreAlbum() async {
    try {
      final store = await SharedPreferences.getInstance();
      if (!mounted) return;
      final earnedBeforeRestore = collected.isNotEmpty;
      preferences = store;
      setState(() => collected.addAll(store.getStringList(albumKey) ?? []));
      if (earnedBeforeRestore) await saveAlbum();
    } catch (_) {
      // The game can still keep the album in memory this session.
    }
  }

  Future<void> saveAlbum() async {
    try {
      await preferences?.setStringList(albumKey, collected.toList());
    } catch (_) {
      // The current album stays available if browser storage is disabled.
    }
  }

  void prepareRound() {
    final distractors = animals.where((item) => item != animal).toList()
      ..shuffle(random);
    options = [animal, ...distractors.take(2)]..shuffle(random);
    letters
      ..clear()
      ..addAll(animal.word.split(''))
      ..shuffle(random);
    picks.clear();
    guess = null;
    meaning = false;
    stage = Stage.learn;
    feedback = '';
  }

  Future<void> speak(Animal item, {bool prompt = false}) async {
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
      stage = Stage.find;
      feedback = '';
    });
    unawaited(speak(animal, prompt: true));
  }

  void changeView(bool showAlbum) {
    setState(() => albumOpen = showAlbum);
  }

  void pickAnimal(Animal choice) {
    if (correctChoice) return;
    setState(() {
      guess = choice;
      feedback = correctChoice
          ? 'آفرین! درست پیداش کردی.'
          : 'دوباره گوش کن و امتحان کن.';
    });
    if (correctChoice) unawaited(speak(animal));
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
        final unlocked = collected.add(animal.word);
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
      unawaited(player.dispose());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              header(),
              Expanded(
                child: SingleChildScrollView(
                  key: ValueKey(albumOpen),
                  padding: const EdgeInsets.fromLTRB(20, 32, 20, 36),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1120),
                      child: albumOpen ? album() : lesson(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );

  Widget header() => Material(
        color: Colors.white,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1160),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
              child: Row(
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
                  const Expanded(
                    child: Text('Little Lingo',
                        style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -1)),
                  ),
                  nav('بازی', Icons.extension_outlined, !albumOpen,
                      () => changeView(false)),
                  const SizedBox(width: 4),
                  nav('آلبوم', Icons.auto_stories_outlined, albumOpen,
                      () => changeView(true)),
                ],
              ),
            ),
          ),
        ),
      );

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

  Widget lesson() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Directionality(
            textDirection: TextDirection.rtl,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                chip('دنیای حیوانات', Icons.pets_outlined, mint, green),
                const SizedBox(height: 10),
                const Text('آماده‌ای یک کلمه یاد بگیری؟',
                    style: TextStyle(
                        fontSize: 32,
                        height: 1.4,
                        fontWeight: FontWeight.w900)),
                const Text('با تصویر، صدا و بازی انگلیسی تمرین کن.',
                    style: TextStyle(color: muted, fontSize: 16, height: 1.8)),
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
                      'حیوان ${persian(animalIndex + 1)} از ${persian(animals.length)}',
                      style: const TextStyle(
                          color: muted, fontWeight: FontWeight.w700)),
                ],
              ),
              const SizedBox(height: 16),
              switchStage(),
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
            const Text('اسم این حیوان چیه؟',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 21)),
            Text(animal.word,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.right,
                style: const TextStyle(
                    fontSize: 52,
                    height: 1.16,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -2)),
            const SizedBox(height: 13),
            FilledButton.icon(
              onPressed: () => speak(animal),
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
          const Text('به صدا گوش کن و تصویر درست را بزن.',
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilledButton.icon(
              onPressed: () => speak(animal, prompt: true),
              icon: const Icon(Icons.volume_up_rounded),
              label: const Text('دوباره گوش کن'),
            ),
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
                          label:
                              'تصویر ${persian(options.indexOf(choice) + 1)}',
                          child: InkWell(
                            key: ValueKey('choice-${choice.word}'),
                            borderRadius: BorderRadius.circular(17),
                            onTap: () => pickAnimal(choice),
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
                  stage = Stage.spell;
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
              onPressed: () => speak(animal),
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
                        style: const TextStyle(
                            fontWeight: FontWeight.w900, fontSize: 22)),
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
          else
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FilledButton(
                onPressed: () => setState(() {
                  if (animalIndex == animals.length - 1) albumOpen = true;
                  animalIndex = (animalIndex + 1) % animals.length;
                  prepareRound();
                }),
                child: Text(animalIndex == animals.length - 1
                    ? 'بریم آلبوم'
                    : 'حیوان بعدی'),
              ),
            ),
        ],
      );

  Widget status() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Semantics(
          liveRegion: true,
          child: Text(feedback,
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontWeight: FontWeight.w800, color: green)),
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
                  const Text('آلبوم حیوانات من',
                      style:
                          TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
                  Text(
                      '${persian(collected.length)} از ${persian(animals.length)} کارت',
                      style: const TextStyle(color: muted, height: 1.6)),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      minHeight: 8,
                      value: collected.length / animals.length,
                      backgroundColor: Colors.white70,
                      color: green,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: () => changeView(true),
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
            const Text('آلبوم حیوانات من',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 32)),
            Text(
              collected.isEmpty
                  ? 'اولین کلمه را کامل کن تا کارت آن به آلبوم اضافه شود.'
                  : '${persian(collected.length)} از ${persian(animals.length)} کارت جمع کرده‌ای. برای شنیدن تلفظ، کارت را بزن.',
              style: const TextStyle(color: muted, fontSize: 16, height: 1.8),
            ),
            const SizedBox(height: 18),
            LayoutBuilder(builder: (context, constraints) {
              final columns = constraints.maxWidth >= 660 ? 3 : 2;
              final width =
                  (constraints.maxWidth - (columns - 1) * 12) / columns;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final item in animals)
                    SizedBox(width: width, child: albumCard(item)),
                ],
              );
            }),
          ],
        ),
      );

  Widget albumCard(Animal item) {
    final unlocked = collected.contains(item.word);
    return panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (unlocked)
            InkWell(
              onTap: () => speak(item),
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
              onPressed: () => speak(item),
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

String persian(int number) => number
    .toString()
    .split('')
    .map((digit) => '۰۱۲۳۴۵۶۷۸۹'[int.parse(digit)])
    .join();

Widget art(Animal item, double? height) => ClipRRect(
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
          Text(label,
              style: TextStyle(color: foreground, fontWeight: FontWeight.w800)),
        ],
      ),
    );
