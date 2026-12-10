import 'package:flutter/material.dart';

class WordCard {
  const WordCard(this.word, this.meaning, this.color);

  final String word;
  final String meaning;
  final Color color;
  String get image => 'assets/quiz/art/$word.jpg';
  String sound(bool prompt) =>
      'assets/quiz/audio/${prompt ? 'find_' : ''}$word.m4a';
}

enum World {
  animals(
      'حیوانات', 'سفر به دنیای حیوانات', Icons.pets_rounded, Color(0xff176450)),
  fruits(
      'میوه‌ها', 'ماجراجویی در باغ میوه', Icons.eco_rounded, Color(0xff9a472f));

  const World(this.label, this.title, this.icon, this.accent);
  final String label;
  final String title;
  final IconData icon;
  final Color accent;

  List<List<WordCard>> get levels =>
      this == animals ? animalLevels : fruitLevels;
}

const animalLevels = <List<WordCard>>[
  [
    WordCard('cat', 'گربه', Color(0xffc9efda)),
    WordCard('dog', 'سگ', Color(0xffdadefa)),
    WordCard('rabbit', 'خرگوش', Color(0xffffdfcd)),
    WordCard('elephant', 'فیل', Color(0xffcfebfa)),
    WordCard('lion', 'شیر', Color(0xfff8ebbb)),
    WordCard('fish', 'ماهی', Color(0xffcdf3ed)),
  ],
  [
    WordCard('cow', 'گاو', Color(0xffc9efda)),
    WordCard('horse', 'اسب', Color(0xffdadefa)),
    WordCard('duck', 'اردک', Color(0xffffdfcd)),
    WordCard('sheep', 'گوسفند', Color(0xffcfebfa)),
    WordCard('goat', 'بز', Color(0xfff8ebbb)),
    WordCard('chicken', 'مرغ', Color(0xffcdf3ed)),
  ],
  [
    WordCard('bear', 'خرس', Color(0xffc9efda)),
    WordCard('wolf', 'گرگ', Color(0xffdadefa)),
    WordCard('fox', 'روباه', Color(0xffffdfcd)),
    WordCard('deer', 'گوزن', Color(0xffcfebfa)),
    WordCard('zebra', 'گورخر', Color(0xfff8ebbb)),
    WordCard('giraffe', 'زرافه', Color(0xffcdf3ed)),
  ],
  [
    WordCard('tiger', 'ببر', Color(0xffc9efda)),
    WordCard('monkey', 'میمون', Color(0xffdadefa)),
    WordCard('panda', 'پاندا', Color(0xffffdfcd)),
    WordCard('crocodile', 'تمساح', Color(0xffcfebfa)),
    WordCard('hippo', 'اسب آبی', Color(0xfff8ebbb)),
    WordCard('rhino', 'کرگدن', Color(0xffcdf3ed)),
  ],
  [
    WordCard('turtle', 'لاک‌پشت', Color(0xffc9efda)),
    WordCard('whale', 'نهنگ', Color(0xffdadefa)),
    WordCard('dolphin', 'دلفین', Color(0xffffdfcd)),
    WordCard('shark', 'کوسه', Color(0xffcfebfa)),
    WordCard('penguin', 'پنگوئن', Color(0xfff8ebbb)),
    WordCard('octopus', 'هشت‌پا', Color(0xffcdf3ed)),
  ],
];

const fruitLevels = <List<WordCard>>[
  [
    WordCard('apple', 'سیب', Color(0xffc9efda)),
    WordCard('banana', 'موز', Color(0xffdadefa)),
    WordCard('orange', 'پرتقال', Color(0xffffdfcd)),
    WordCard('grape', 'انگور', Color(0xffcfebfa)),
    WordCard('pear', 'گلابی', Color(0xfff8ebbb)),
    WordCard('lemon', 'لیمو زرد', Color(0xffcdf3ed)),
  ],
  [
    WordCard('peach', 'هلو', Color(0xffc9efda)),
    WordCard('plum', 'آلو', Color(0xffdadefa)),
    WordCard('cherry', 'گیلاس', Color(0xffffdfcd)),
    WordCard('strawberry', 'توت‌فرنگی', Color(0xffcfebfa)),
    WordCard('watermelon', 'هندوانه', Color(0xfff8ebbb)),
    WordCard('pineapple', 'آناناس', Color(0xffcdf3ed)),
  ],
  [
    WordCard('kiwi', 'کیوی', Color(0xffc9efda)),
    WordCard('mango', 'انبه', Color(0xffdadefa)),
    WordCard('papaya', 'پاپایا', Color(0xffffdfcd)),
    WordCard('coconut', 'نارگیل', Color(0xffcfebfa)),
    WordCard('fig', 'انجیر', Color(0xfff8ebbb)),
    WordCard('pomegranate', 'انار', Color(0xffcdf3ed)),
  ],
  [
    WordCard('raspberry', 'تمشک', Color(0xffc9efda)),
    WordCard('blueberry', 'بلوبری', Color(0xffdadefa)),
    WordCard('blackberry', 'تمشک سیاه', Color(0xffffdfcd)),
    WordCard('apricot', 'زردآلو', Color(0xffcfebfa)),
    WordCard('melon', 'طالبی', Color(0xfff8ebbb)),
    WordCard('passionfruit', 'میوهٔ گل ساعتی', Color(0xffcdf3ed)),
  ],
  [
    WordCard('dragonfruit', 'میوهٔ اژدها', Color(0xffc9efda)),
    WordCard('guava', 'گواوا', Color(0xffdadefa)),
    WordCard('date', 'خرما', Color(0xffffdfcd)),
    WordCard('lime', 'لیمو سبز', Color(0xffcfebfa)),
    WordCard('grapefruit', 'گریپ‌فروت', Color(0xfff8ebbb)),
    WordCard('persimmon', 'خرمالو', Color(0xffcdf3ed)),
  ],
];
