import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mitt_project_management/app/mitt_app.dart';
import 'package:mitt_project_management/core/api_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  const signedInUser =
      '{"id":1,"name":"Pet Owner","phone":"0800000101","role":"pet_owner","token":"test-token"}';

  Future<void> signIn(WidgetTester tester) async {
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '0800000101');
    await tester.enterText(fields.at(1), 'current-password');
    final button = find.widgetWithText(FilledButton, 'Sign in');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  testWidgets('Shopper must sign in before Explore loads', (tester) async {
    final requests = <String>[];
    final api = ApiClient(
      base: 'http://localhost/api/v1',
      client: MockClient((request) async {
        requests.add(request.url.path);
        final data = switch (request.url.path) {
          '/api/v1/auth/login' => signedInUser,
          '/api/v1/categories' => '[{"id":1,"name":"Food"}]',
          '/api/v1/stores' =>
            '[{"id":2,"name":"Pet Pantry","status":"approved"}]',
          '/api/v1/stores/2/products' => '[{"id":10,"store_id":2,"name":"Kibble","description":"For cats","price_minor":14900,"stock":2}]',
          _ => '[]',
        };
        return http.Response(data, 200);
      }),
    );
    addTearDown(api.close);
    await tester.pumpWidget(MittApp(client: api));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to MITT'), findsOneWidget);
    expect(find.text('Explore'), findsNothing);
    expect(requests, isEmpty);
    await signIn(tester);
    expect(find.text('Categories'), findsOneWidget);
    expect(find.text('Pet Pantry'), findsOneWidget);
    expect(find.text('Kibble'), findsNothing);
    await tester.tap(find.text('Pet Pantry'));
    await tester.pumpAndSettle();
    expect(find.text('Kibble'), findsOneWidget);
    expect(requests, contains('/api/v1/stores/2/products'));

    final add = find.byTooltip('Add to cart');
    final increase = find.byWidgetPredicate(
      (widget) => widget is IconButton && widget.tooltip == 'Increase quantity',
    );
    final decrease = find.byTooltip('Decrease quantity');
    expect(increase, findsNothing);
    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(increase).dy,
      greaterThan(tester.getBottomLeft(add).dy),
    );
    expect(find.text('1'), findsWidgets);
    await tester.tap(increase);
    await tester.pumpAndSettle();
    expect(tester.widget<IconButton>(increase).onPressed, isNull);
    await tester.tap(decrease);
    await tester.pumpAndSettle();
    expect(tester.widget<IconButton>(increase).onPressed, isNotNull);
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(increase, findsNothing);
  });

  testWidgets(
    'Account validates confirmation and returns to sign-in after password change',
    (tester) async {
      tester.view.physicalSize = const Size(560, 960);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final changes = <Json>[];
      final api = ApiClient(
        base: 'http://localhost/api/v1',
        client: MockClient((request) async {
          switch (request.url.path) {
            case '/api/v1/auth/login':
              return http.Response(signedInUser, 200);
            case '/api/v1/auth/password':
              changes.add(jsonDecode(request.body) as Json);
              return http.Response('{"ok":true}', 200);
            default:
              return http.Response('[]', 200);
          }
        }),
      );
      addTearDown(api.close);
      await tester.pumpWidget(MittApp(client: api));
      await tester.pumpAndSettle();
      await signIn(tester);
      await tester.tap(find.widgetWithText(NavigationDestination, 'Account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Change password'));
      await tester.pumpAndSettle();
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'current-password');
      await tester.enterText(fields.at(1), 'new-password');
      await tester.enterText(fields.at(2), 'wrong-password');
      final save = find.widgetWithText(FilledButton, 'Save new password');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('The passwords do not match.'), findsOneWidget);
      expect(changes, isEmpty);
      await tester.enterText(fields.at(2), 'new-password');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(changes.single, {
        'phone': '0800000101',
        'old_password': 'current-password',
        'new_password': 'new-password',
        'confirmation': 'new-password',
      });
      expect(api.token, isNull);
      expect(
        find.text('Password changed. Sign in with your new password.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('Failed server logout still clears the local session', (
    tester,
  ) async {
    final api = ApiClient(
      base: 'http://localhost/api/v1',
      client: MockClient(
        (request) async => switch (request.url.path) {
          '/api/v1/auth/login' => http.Response(signedInUser, 200),
          '/api/v1/auth/logout' => throw http.ClientException('Offline'),
          _ => http.Response('[]', 200),
        },
      ),
    );
    addTearDown(api.close);
    await tester.pumpWidget(MittApp(client: api));
    await tester.pumpAndSettle();
    await signIn(tester);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to MITT'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(api.token, isNull);
    expect(
      await const FlutterSecureStorage().read(key: 'mitt_session'),
      isNull,
    );
  });
}
