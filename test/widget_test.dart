import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:multi_lang_logo_quiz/main.dart';
import 'package:multi_lang_logo_quiz/catalog.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('migrates the legacy album and resumes the unfinished level', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'little_lingo_album': ['cat', 'dog'],
    });
    await tester.pumpWidget(MyApp(playAudio: (_) async {}));
    await tester.pumpAndSettle();
    final store = await SharedPreferences.getInstance();
    final saved = jsonDecode(store.getString('little_lingo_progress')!) as Map;
    expect(saved['version'], 1);
    expect(saved['words'], containsAll(['cat', 'dog']));
    expect(
      store.getStringList('little_lingo_album'),
      containsAll(['cat', 'dog']),
    );

    await tester.tap(find.byKey(const ValueKey('world-animals')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('level-0')));
    await tester.pumpAndSettle();
    expect(find.text('rabbit'), findsOneWidget);
  });

  testWidgets('does not overwrite an unsupported save', (tester) async {
    const futureSave = '{"version":2,"words":["unknown"]}';
    SharedPreferences.setMockInitialValues({
      'little_lingo_album': ['cat'],
      'little_lingo_progress': futureSave,
    });
    await tester.pumpWidget(MyApp(playAudio: (_) async {}));
    await tester.pumpAndSettle();
    final store = await SharedPreferences.getInstance();
    expect(store.getString('little_lingo_progress'), futureSave);
    await tester.tap(find.text('آلبوم'));
    await tester.pumpAndSettle();
    expect(find.text('cat'), findsOneWidget);
  });


  testWidgets('Listens, retries, spells cat and opens the saved album card',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final clips = <String>[];
    await tester
        .pumpWidget(MyApp(playAudio: (asset) async => clips.add(asset)));
    await tester.pumpAndSettle();

    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap(find.byKey(const ValueKey('world-animals')));
    expect(find.text('سطح ۵'), findsOneWidget);
    await tap(find.byKey(const ValueKey('level-0')));
    await tap(find.text('تلفظ را بشنو'));
    expect(clips.last, endsWith('/cat.m4a'));
    await tap(find.text('معنی فارسی'));
    expect(find.text('گربه'), findsOneWidget);
    await tap(find.byKey(const Key('go-find')));
    expect(clips.last, endsWith('/find_cat.m4a'));
    final incorrect = find
        .byWidgetPredicate(
          (widget) =>
              widget is InkWell &&
              widget.key is ValueKey<String> &&
              (widget.key as ValueKey<String>).value.startsWith('choice-') &&
              widget.key != const ValueKey('choice-cat'),
        )
        .first;
    await tap(incorrect);
    expect(find.text('دوباره گوش کن و امتحان کن.'), findsOneWidget);
    await tap(find.byKey(const ValueKey('choice-cat')));
    await tap(find.byKey(const Key('go-spell')));
    for (final letter in 'cat'.split('')) {
      await tap(find.widgetWithText(FilledButton, letter));
    }
    await tap(find.text('آلبوم'));
    await tap(find.text('cat'));
    expect(clips.last, endsWith('/cat.m4a'));

    final store = await SharedPreferences.getInstance();
    expect(store.getStringList('little_lingo_album'), ['cat']);
  });

  testWidgets('Fruit words unlock the next level and persist across entry',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final clips = <String>[];
    await tester
        .pumpWidget(MyApp(playAudio: (asset) async => clips.add(asset)));
    await tester.pumpAndSettle();

    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    final fruit = find.byKey(const ValueKey('world-fruits'));
    final first = find.byKey(const ValueKey('level-0'));
    final second = find.byKey(const ValueKey('level-1'));

    await tap(fruit);
    expect(tester.widget<GameTile>(second).onTap, isNull);
    await tap(first);
    for (final item in fruitLevels.first) {
      expect(find.text(item.word), findsOneWidget);
      await tap(find.byKey(const Key('go-find')));
      expect(clips.last, endsWith('/find_${item.word}.m4a'));
      await tap(find.byKey(ValueKey('choice-${item.word}')));
      await tap(find.byKey(const Key('go-spell')));
      for (var index = 0; index < item.word.length; index++) {
        await tap(find.text('راهنما'));
      }
      final last = item == fruitLevels.first.last;
      await tap(find.text(last ? 'پایان سطح' : 'واژهٔ بعدی'));
    }
    expect(find.text('سطح ۱ کامل شد!'), findsOneWidget);
    await tap(find.text('بازگشت به نقشه'));
    expect(tester.widget<GameTile>(second).onTap, isNotNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester
        .pumpWidget(MyApp(playAudio: (asset) async => clips.add(asset)));
    await tester.pumpAndSettle();
    await tap(fruit);
    expect(tester.widget<GameTile>(second).onTap, isNotNull);
    await tap(second);
    expect(find.text('peach'), findsOneWidget);
  });
}
