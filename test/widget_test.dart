import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rayvvin_merchant/core/rayvvin_theme.dart';
import 'package:rayvvin_merchant/core/uk_constants.dart';
import 'package:rayvvin_merchant/widgets/studio_widgets.dart';

void main() {
  group('UK GBP & Banking Helpers', () {
    test('formats Medusa pence and wallet pounds in £ GBP', () {
      expect(formatPence(500, 'gbp'), '£5.00');
      expect(formatPence(1499, 'gbp'), '£14.99');
      expect(formatPounds(155.5, 'gbp'), '£155.50');
    });

    test('formats and validates UK Sort Code and 8-digit account number', () {
      expect(formatSortCode('200000'), '20-00-00');
      expect(formatSortCode('04-00-04'), '04-00-04');
      expect(isValidSortCode('20-00-00'), isTrue);
      expect(isValidSortCode('2000'), isFalse);
      expect(isValidUkAccountNumber('12345678'), isTrue);
      expect(isValidUkAccountNumber('1234567'), isFalse);
    });

    test('formats UK postcodes cleanly', () {
      expect(formatUkPostcode('se155bs'), 'SE15 5BS');
      expect(formatUkPostcode('sw9 7ap'), 'SW9 7AP');
    });
  });

  group('Rayvvin Merchant Studio Widgets', () {
    testWidgets('renders StatusBadge, HairlineCard, and GbpRevenueChart', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: RayvvinTheme.light(),
          home: const Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  HairlineCard(
                    child: Row(
                      children: [
                        Text('Peckham Naija Foods'),
                        StatusBadge(status: 'not_fulfilled'),
                        StatusBadge(status: 'chilled'),
                      ],
                    ),
                  ),
                  GbpRevenueChart(
                    points: [42.5, 88.0, 125.0],
                    labels: ['01 Dec', '02 Dec', '03 Dec'],
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.text('Peckham Naija Foods'), findsOneWidget);
      expect(find.text('Needs Packing'), findsOneWidget);
      expect(find.text('Chilled'), findsOneWidget);
      expect(find.text('01 Dec'), findsOneWidget);
      expect(find.text('03 Dec'), findsOneWidget);
    });
  });
}
