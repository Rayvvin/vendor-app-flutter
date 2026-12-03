import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:rayvvin_merchant/core/rayvvin_theme.dart';
import 'package:rayvvin_merchant/core/uk_constants.dart';
import 'package:rayvvin_merchant/screens/splash_screen.dart';
import 'package:rayvvin_merchant/widgets/studio_widgets.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en_GB', null);
  });

  group('UK GBP, Date & Banking Helpers', () {
    test('formats Medusa pence and wallet pounds in £ GBP', () {
      expect(formatPence(500, 'gbp'), '£5.00');
      expect(formatPence(1499, 'gbp'), '£14.99');
      expect(formatPounds(155.5, 'gbp'), '£155.50');
    });

    test('formats en_GB dates cleanly without throwing LocaleDataException', () {
      final dt = DateTime.utc(2026, 12, 3, 14, 30);
      expect(formatUkDate(dt), contains('Dec 2026'));
      expect(formatUkDate(dt, withTime: true), contains('Dec 2026'));
      expect(formatUkDate(null), '—');
    });

    test('uses live Render production API by default instead of localhost', () {
      expect(RayvvinConfig.defaultMedusaBaseUrl, startsWith('https://'));
      expect(RayvvinConfig.defaultMedusaBaseUrl, isNot(contains('localhost')));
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

  group('Rayvvin Merchant Studio Widgets & Splash', () {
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

    testWidgets('renders branded RayvvinSplashScreen cleanly at 360x800', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: RayvvinTheme.light(),
          home: const RayvvinSplashScreen(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('UK MERCHANT STUDIO · £ GBP'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders 4-tile MerchantQuickAction dock cleanly at 360x800', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: RayvvinTheme.light(),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  MerchantQuickAction(
                    icon: Icons.add_box_outlined,
                    label: 'Add Item',
                    accentColor: RayvvinColors.terracotta,
                    onTap: () {},
                  ),
                  const SizedBox(width: 10),
                  MerchantQuickAction(
                    icon: Icons.local_shipping_outlined,
                    label: 'Pack Orders',
                    badgeCount: 4,
                    onTap: () {},
                  ),
                  const SizedBox(width: 10),
                  MerchantQuickAction(
                    icon: Icons.currency_pound_rounded,
                    label: 'Withdraw',
                    accentColor: RayvvinColors.teal,
                    onTap: () {},
                  ),
                  const SizedBox(width: 10),
                  MerchantQuickAction(
                    icon: Icons.storefront_outlined,
                    label: 'Shop Status',
                    onTap: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.text('Add Item'), findsOneWidget);
      expect(find.text('Pack Orders'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
