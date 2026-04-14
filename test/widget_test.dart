import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snake_game/main.dart';

void main() {
  // ═══════════════════════════════════════════
  // DIRECTION ENUM TESZTEK
  // ═══════════════════════════════════════════
  group('Direction – ellentétes irány logika', () {
    test('fel és le ellentétes', () {
      expect(Direction.up.isOpposite(Direction.down), isTrue);
    });

    test('le és fel ellentétes', () {
      expect(Direction.down.isOpposite(Direction.up), isTrue);
    });

    test('bal és jobb ellentétes', () {
      expect(Direction.left.isOpposite(Direction.right), isTrue);
    });

    test('jobb és bal ellentétes', () {
      expect(Direction.right.isOpposite(Direction.left), isTrue);
    });

    test('fel és bal NEM ellentétes', () {
      expect(Direction.up.isOpposite(Direction.left), isFalse);
    });

    test('jobb és fel NEM ellentétes', () {
      expect(Direction.right.isOpposite(Direction.up), isFalse);
    });
  });

  // ═══════════════════════════════════════════
  // WIDGET TESZTEK
  // ═══════════════════════════════════════════
  group('SnakeApp – UI megjelenés', () {
    testWidgets('Az alkalmazás elindul és a SNAKE felirat látható',
        (WidgetTester tester) async {
      await tester.pumpWidget(const SnakeApp());
      expect(find.text('SNAKE'), findsOneWidget);
    });

    testWidgets('Kezdetben a pontszám 00000 értéket mutat',
        (WidgetTester tester) async {
      await tester.pumpWidget(const SnakeApp());
      expect(find.text('00000'), findsWidgets);
    });

    testWidgets('Megjelenik az indítási útmutató szöveg',
        (WidgetTester tester) async {
      await tester.pumpWidget(const SnakeApp());
      expect(find.text('KOPPINTS AZ INDÍTÁSHOZ'), findsOneWidget);
    });

    testWidgets('A D-Pad iránygombok megjelennek',
        (WidgetTester tester) async {
      await tester.pumpWidget(const SnakeApp());
      expect(find.text('▲'), findsOneWidget);
      expect(find.text('▼'), findsOneWidget);
      expect(find.text('◄'), findsOneWidget);
      expect(find.text('►'), findsOneWidget);
    });

    testWidgets('A PONT és LEGJOBB feliratok láthatók',
        (WidgetTester tester) async {
      await tester.pumpWidget(const SnakeApp());
      expect(find.text('PONT'), findsOneWidget);
      expect(find.text('LEGJOBB'), findsOneWidget);
    });
  });
}
