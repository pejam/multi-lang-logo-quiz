import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
      final atBreak = item == fruitLevels.first[2];
      if (atBreak) {
        expect(find.text('دور کوتاه کامل شد!'), findsOneWidget);
        await tap(find.text('پیشنهاد بازی بدون صفحه'));
        expect(find.textContaining('با یک بزرگ‌تر'), findsOneWidget);
      }
      await tap(find.text(last
          ? 'پایان سطح'
          : atBreak
              ? 'ادامهٔ بازی'
              : 'واژهٔ بعدی'));
    }
    expect(find.text('سطح ۱ کامل شد!'), findsOneWidget);
    await tap(find.text('فعلاً تمام'));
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

  testWidgets('short round can stop and resume the next uncompleted word',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MyApp(playAudio: (_) async {}));
    await tester.pumpAndSettle();

    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    final world = find.byKey(const ValueKey('world-animals'));
    final level = find.byKey(const ValueKey('level-0'));
    await tap(world);
    await tap(level);
    for (final item in animalLevels.first.take(3)) {
      await tap(find.byKey(const Key('go-find')));
      await tap(find.byKey(ValueKey('choice-${item.word}')));
      await tap(find.byKey(const Key('go-spell')));
      for (final _ in item.word.split('')) {
        await tap(find.text('راهنما'));
      }
      if (item != animalLevels.first[2]) await tap(find.text('واژهٔ بعدی'));
    }
    expect(find.text('ادامهٔ بازی'), findsOneWidget);
    expect(find.text('elephant'), findsNothing);
    await tap(find.text('فعلاً تمام'));
    expect(find.text('۳ از ۶ واژه'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(MyApp(playAudio: (_) async {}));
    await tester.pumpAndSettle();
    await tap(world);
    await tap(level);
    expect(find.text('elephant'), findsOneWidget);
  });

  testWidgets('accessibility settings persist and silent matching works',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final clips = <String>[];
    Future<void> launch() async {
      await tester
          .pumpWidget(MyApp(playAudio: (asset) async => clips.add(asset)));
      await tester.pumpAndSettle();
    }

    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await launch();
    await tap(find.byTooltip('تنظیمات صدا و حرکت'));
    await tap(find.text('صدای تلفظ'));
    await tap(find.text('حرکت کمتر'));
    await tap(find.text('جلوه‌های جشن'));
    await tap(find.text('بستن'));
    await tester.pumpWidget(const SizedBox.shrink());
    await launch();
    await tap(find.byKey(const ValueKey('world-animals')));
    await tap(find.byKey(const ValueKey('level-0')));
    await tap(find.byKey(const Key('go-find')));
    expect(find.byKey(const Key('visual-target')), findsOneWidget);
    expect(find.textContaining('تمرین دیداری ·'), findsOneWidget);
    expect(
        tester.widget<AnimatedSwitcher>(find.byType(AnimatedSwitcher)).duration,
        Duration.zero);
    await tap(find.byKey(const ValueKey('choice-cat')));
    expect(find.text('آفرین! درست پیداش کردی.'), findsOneWidget);
    expect(find.byType(Celebration), findsNothing);
    expect(clips, isEmpty);
  });

  testWidgets('keyboard and semantic choices work with enlarged RTL text',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final window = tester.binding.window;
    window.physicalSizeTestValue = const Size(360, 800);
    window.devicePixelRatioTestValue = 1;
    tester.binding.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(window.clearPhysicalSizeTestValue);
    addTearDown(window.clearDevicePixelRatioTestValue);
    addTearDown(
        tester.binding.platformDispatcher.clearTextScaleFactorTestValue);
    final semantics = tester.ensureSemantics();
    addTearDown(semantics.dispose);
    await tester.pumpWidget(MyApp(playAudio: (_) async {}));
    await tester.pumpAndSettle();

    Future<void> activate(Finder tile) async {
      final target = tester.element(tile);
      for (var index = 0; index < 12; index++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        var inside = false;
        FocusManager.instance.primaryFocus?.context
            ?.visitAncestorElements((element) {
          inside = element == target;
          return !inside;
        });
        if (inside) {
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
          return;
        }
      }
      fail('Could not reach the tile using Tab');
    }

    await activate(find.byKey(const ValueKey('world-animals')));
    await activate(find.byKey(const ValueKey('level-0')));
    final findButton = find.byKey(const Key('go-find'));
    await tester.ensureVisible(findButton);
    await tester.tap(findButton);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('تصویر گربه'), findsOneWidget);
    expect(
        Directionality.of(
            tester.element(find.byKey(const ValueKey('choice-cat')))),
        TextDirection.rtl);
    expect(tester.takeException(), isNull);
  });
}
