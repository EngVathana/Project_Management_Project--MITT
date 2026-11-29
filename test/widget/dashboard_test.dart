import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mitt_project_management/core/api_client.dart';
import 'package:mitt_project_management/features/admin/admin_repository.dart';
import 'package:mitt_project_management/features/admin/admin_view.dart';
import 'package:mitt_project_management/features/store_owner/seller_repository.dart';
import 'package:mitt_project_management/features/store_owner/seller_view.dart';

Future<void> openDashboard(
  WidgetTester tester,
  Size size,
  Widget dashboard,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('MITT')),
        body: dashboard,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

ApiClient mockDashboardApi(Object Function(http.Request) respond) {
  final api = ApiClient(
    base: 'http://localhost/api/v1',
    client: MockClient(
      (request) async => http.Response(jsonEncode(respond(request)), 200),
    ),
  );
  addTearDown(api.close);
  return api;
}

void main() {
  testWidgets('Admin dashboard keeps all sections reachable on a desktop', (
    tester,
  ) async {
    final api = mockDashboardApi(
      (request) => switch (request.url.path) {
        '/api/v1/admin/users' => [
          {
            'id': 1,
            'name': 'Sample user',
            'phone': '0800000101',
            'role': 'pet_owner',
            'banned_until': null,
          },
        ],
        '/api/v1/admin/store-applications' => [
          {
            'id': 2,
            'name': 'Pet Pantry',
            'status': 'pending',
            'license_id': 1,
            'filename': 'license.pdf',
          },
        ],
        '/api/v1/categories' => [
          {'id': 1, 'name': 'Food'},
        ],
        _ => throw StateError('Unexpected request ${request.url}'),
      },
    );

    await openDashboard(
      tester,
      const Size(1440, 900),
      AdminView(repository: AdminRepository(api)),
    );
    expect(find.text('Sample user'), findsOneWidget);
    await tester.tap(find.text('Store requests'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('View license'));
    await tester.pumpAndSettle();
    expect(find.text('Approve'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Categories').first);
    await tester.pumpAndSettle();
    expect(find.text('Food'), findsOneWidget);
    expect(find.text('Add category'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Store dashboard fits a narrow screen and keeps order actions accessible',
    (tester) async {
      final updates = <String>[];
      final api = mockDashboardApi((request) {
        if (request.method == 'POST') {
          updates.add(request.url.path);
          return {'ok': true};
        }
        return switch (request.url.path) {
          '/api/v1/seller/stores' => [
            {
              'id': 2,
              'name': 'Pet Pantry with a longer store name',
              'status': 'approved',
            },
          ],
          '/api/v1/seller/stores/2/products' => [
            {
              'id': 4,
              'name': 'Cat food',
              'description': 'Dry food for cats',
              'price_minor': 1250,
              'stock': 0,
            },
          ],
          '/api/v1/seller/stores/2/orders' => [
            {
              'id': 6,
              'status': 'placed',
              'lines': [
                {'name': 'Cat food', 'quantity': 2, 'unit_price_minor': 1250},
              ],
            },
          ],
          _ => throw StateError('Unexpected request ${request.url}'),
        };
      });

      await openDashboard(
        tester,
        const Size(375, 812),
        SellerView(repository: SellerRepository(api)),
      );
      expect(find.text('Cat food'), findsOneWidget);
      await tester.tap(find.text('Stock'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Manage stock'), findsOneWidget);
      await tester.tap(find.text('Deliveries'));
      await tester.pumpAndSettle();
      final confirm = find.text('Confirm order');
      await tester.scrollUntilVisible(confirm, 180);
      await tester.pumpAndSettle();
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(updates, ['/api/v1/orders/6/confirm']);
      await tester.tap(find.text('Registration'));
      await tester.pumpAndSettle();
      expect(find.text('Register a store'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
