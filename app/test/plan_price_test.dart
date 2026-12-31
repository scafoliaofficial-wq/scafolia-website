import 'package:flutter_test/flutter_test.dart';
import 'package:goldfish_aquarium/features/cms/plan_price.dart';

List<String> rows(String? text) => [
  for (final l in planPriceLines(text))
    l.price == null ? l.label : '${l.label} => ${l.price}',
];

void main() {
  test('one pair per line', () {
    expect(rows('1–2 ft ₹1,500\n3–4 ft    ₹2,500\n\n4-6 ft - ₹3500'), [
      '1–2 ft => ₹1,500',
      '3–4 ft => ₹2,500',
      '4–6 ft => ₹3,500',
    ]);
  });

  test('older plans with several pairs on one line', () {
    const want = ['1–2 ft => ₹1,500', '3–4 ft => ₹2,500', '5–6 ft => ₹3,500'];
    expect(rows('1-2ft: ₹1500 3-4ft: ₹2500 5-6ft: ₹3500'), want);
    expect(rows('1-2ft: ₹1500, 3-4ft: ₹2500, 5-6ft: ₹3500.'), want);
    expect(rows('1-2 ft ₹1,500 | 3-4 ft ₹2,500 | 5-6 ft ₹3,500'), want);
  });

  test('units, ranges and suffixes stay with their price', () {
    expect(rows('Up to 60 cm: Rs. 1200/visit'), [
      'Up to 60 cm => Rs. 1,200/visit',
    ]);
    expect(rows('2 ft ₹1500 - ₹2000 3 ft ₹150000+'), [
      '2 ft => ₹1,500 - ₹2,000',
      '3 ft => ₹1,50,000+',
    ]);
    expect(rows('Nano: ₹900'), ['Nano => ₹900']);
  });

  test('other text is shown exactly as saved', () {
    for (final t in [
      'From ₹1,500/month',
      'From 1,500 / visit',
      'Custom quote',
      '1-2ft: ₹1500 plus travel',
      '₹999/mo',
    ]) {
      expect(rows(t), [t]);
    }
  });

  test('no price', () {
    expect(rows(null), isEmpty);
    expect(rows(' \n '), isEmpty);
  });

  test('onePricePerLine keeps what was typed', () {
    expect(
      onePricePerLine('1-2ft: ₹1500 3-4ft: ₹2500'),
      '1-2ft: ₹1500\n3-4ft: ₹2500',
    );
    expect(onePricePerLine('From ₹1,500/month'), 'From ₹1,500/month');
    expect(onePricePerLine(''), '');
  });
}
