import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:multi_lang_logo_quiz/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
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

    await tap(find.text('تلفظ را بشنو'));
    expect(clips.last, endsWith('/cat.wav'));
    await tap(find.text('معنی فارسی'));
    expect(find.text('گربه'), findsOneWidget);
    await tap(find.byKey(const Key('go-find')));
    expect(clips.last, endsWith('/find_cat.wav'));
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
    expect(clips.last, endsWith('/cat.wav'));

    final store = await SharedPreferences.getInstance();
    expect(store.getStringList('little_lingo_album'), ['cat']);
  });
}
