import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:stockflow_app/admin_screens.dart';
import 'package:stockflow_app/api_service.dart';
import 'package:stockflow_app/main.dart';
import 'package:stockflow_app/theme.dart';
import 'package:stockflow_app/voice_assistant.dart';
import 'package:stockflow_app/widgets/common/common.dart';

class _FakeClient extends http.BaseClient {
  _FakeClient({this.fail = false, this.userRole = 'USER'});

  bool fail;
  String userRole;
  final List<http.BaseRequest> requests = <http.BaseRequest>[];
  final Map<String, String> roleOverrides = <String, String>{};
  Map<String, dynamic>? webAuthnVerifyBody;
  Map<String, dynamic>? webAuthnRegisterBody;

  List<Map<String, dynamic>> products = [
    {
      'id': 'p1',
      'name': 'Coca-Cola 500ml',
      'sku': 'BEV-001',
      'barcode': '616110001001',
      'qty': 48,
      'reorderLevel': 20,
      'costPrice': 1500,
      'sellingPrice': 2000,
    },
    {
      'id': 'p2',
      'name': 'Lays Chips 100g',
      'sku': 'SNC-014',
      'barcode': '616110001014',
      'qty': 6,
      'reorderLevel': 10,
      'costPrice': 2500,
      'sellingPrice': 3500,
    },
    {
      'id': 'p3',
      'name': 'Wireless Mouse',
      'sku': 'ELC-220',
      'barcode': '616110002220',
      'qty': 42,
      'reorderLevel': 10,
      'costPrice': 28000,
      'sellingPrice': 38000,
    },
  ];

  List<Map<String, dynamic>> movements = [
    {
      'id': 'm1',
      'productId': 'p1',
      'product': {'id': 'p1', 'name': 'Coca-Cola 500ml', 'sku': 'BEV-001'},
      'action': 'in',
      'quantity': 12,
      'note': 'Supplier delivery',
      'createdAt': '2026-11-25T08:00:00.000Z',
    },
  ];

  Map<String, dynamic> get _user => <String, dynamic>{
        'id': 'u1',
        'name': 'StockFlow User',
        'email': 'user@stockflow.io',
        'role': roleOverrides['u1'] ?? userRole,
      };

  Map<String, dynamic> get _secondUser => <String, dynamic>{
        'id': 'u2',
        'name': 'Admin User',
        'email': 'admin@stockflow.io',
        'role': roleOverrides['u2'] ?? 'USER',
      };

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request);
    if (fail) throw const SocketException('offline');

    final uri = request.url;
    Map<String, dynamic>? body;
    if (request is http.Request && request.body.isNotEmpty) {
      body = jsonDecode(request.body) as Map<String, dynamic>;
    }

    late final Object payload;
    var status = 200;

    if (uri.path == '/api/auth/login' && request.method == 'POST') {
      payload = {
        'success': true,
        'data': {'user': _user, 'token': 'session-token'},
      };
    } else if (uri.path == '/api/auth/register' && request.method == 'POST') {
      payload = {
        'success': true,
        'data': {
          'user': <String, dynamic>{
            'id': 'u-new',
            'name': body?['name'] ?? 'New User',
            'email': body?['email'] ?? 'new@stockflow.io',
            'role': 'USER',
          },
          'token': 'session-token',
        },
      };
    } else if (uri.path == '/api/auth/me' && request.method == 'GET') {
      payload = {
        'success': true,
        'data': {'user': _user},
      };
    } else if (uri.path == '/api/users' && request.method == 'GET') {
      payload = {
        'success': true,
        'data': {'users': [_user, _secondUser]},
      };
    } else if (uri.path.startsWith('/api/users/') &&
        uri.path.endsWith('/role') &&
        request.method == 'PUT') {
      final id = uri.path.split('/')[3];
      final newRole = body?['role']?.toString() ?? 'USER';
      roleOverrides[id] = newRole;
      if (id == 'u1') userRole = newRole;
      final user = id == 'u1' ? _user : _secondUser;
      payload = {
        'success': true,
        'data': {'user': {...user, 'role': newRole}},
      };
    } else if (uri.path == '/api/products' && request.method == 'GET') {
      final search = uri.queryParameters['search']?.toLowerCase() ?? '';
      final matches = products.where((product) {
        if (search.isEmpty) return true;
        return '${product['name']} ${product['sku']} ${product['barcode']}'
            .toLowerCase()
            .contains(search);
      }).toList();
      payload = {
        'success': true,
        'products': matches,
        'meta': {
          'page': 1,
          'limit': 100,
          'total': matches.length,
          'totalPages': 1,
          'hasNext': false,
        },
      };
    } else if (uri.path == '/api/movements' && request.method == 'GET') {
      payload = {
        'success': true,
        'movements': movements,
        'meta': {
          'page': 1,
          'limit': 100,
          'total': movements.length,
          'totalPages': 1,
          'hasNext': false,
        },
      };
    } else if (uri.path == '/api/movements' && request.method == 'POST') {
      final product = products.firstWhere((p) => p['id'] == body?['productId']);
      final action = body?['action'] as String;
      final quantity = body?['quantity'] as int;
      product['qty'] = action == 'in'
          ? (product['qty'] as int) + quantity
          : (product['qty'] as int) - quantity;
      final movement = {
        'id': 'm${movements.length + 1}',
        'productId': product['id'],
        'product': {
          'id': product['id'],
          'name': product['name'],
          'sku': product['sku'],
          'qty': product['qty'],
        },
        'action': action,
        'quantity': quantity,
        'note': body?['note'],
        'createdAt': DateTime.now().toUtc().toIso8601String(),
      };
      movements.insert(0, movement);
      status = 201;
      payload = {'success': true, 'data': {'movement': movement}};
    } else if (uri.path == '/api/auth/webauthn/login/options' &&
        request.method == 'GET') {
      payload = {
        'success': true,
        'data': {'challengeId': 'challenge-1'},
      };
    } else if (uri.path == '/api/auth/webauthn/login/verify' &&
        request.method == 'POST') {
      webAuthnVerifyBody = body;
      payload = {
        'success': true,
        'data': {'user': _user, 'token': 'webauthn-token'},
      };
    } else if (uri.path == '/api/auth/webauthn/register/options' &&
        request.method == 'GET') {
      payload = {
        'success': true,
        'data': {'challengeId': 'register-challenge'},
      };
    } else if (uri.path == '/api/auth/webauthn/register/verify' &&
        request.method == 'POST') {
      webAuthnRegisterBody = body;
      payload = {'success': true, 'data': <String, dynamic>{}};
    } else if (uri.path == '/api/products' && request.method == 'POST') {
      final product = <String, dynamic>{
        'id': 'p${products.length + 1}',
        'name': body?['name'],
        'sku': body?['sku'],
        'barcode': body?['barcode'],
        'qty': body?['qty'] ?? 0,
        'reorderLevel': body?['reorderLevel'] ?? 0,
        'costPrice': body?['costPrice'] ?? 0,
        'sellingPrice': body?['sellingPrice'] ?? 0,
        'imageUrl': body?['imageUrl'],
      };
      products.insert(0, product);
      status = 201;
      payload = {'success': true, 'data': {'product': product}};
    } else {
      status = 404;
      payload = {
        'success': false,
        'error': {'message': 'Route not found'},
      };
    }

    return http.StreamedResponse(
      Stream.value(utf8.encode(jsonEncode(payload))),
      status,
      headers: {'content-type': 'application/json'},
    );
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  Future<void> pumpApp(WidgetTester tester, _FakeClient client) async {
    await tester.pumpWidget(StockFlowApp(api: ApiService(client: client)));
    await tester.pump();
    await tester.pumpAndSettle();
  }

  Future<void> fillLogin(WidgetTester tester) async {
    await tester.enterText(
        find.byType(TextFormField).at(0), 'user@stockflow.io');
    await tester.enterText(
        find.byType(TextFormField).at(1), 'S3curePass!');
  }

  testWidgets('signs in and shows stock value and alerts from the backend',
      (tester) async {
    final client = _FakeClient();
    await pumpApp(tester, client);

    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);

    await fillLogin(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('Here is your stock overview.'), findsOneWidget);
    expect(find.text('UGX 1,263,000'), findsOneWidget);
    expect(find.text('Low stock'), findsWidgets);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(
        client.requests.any((r) => r.url.path == '/api/auth/login'), isTrue);
  });

  testWidgets('registers a new account live and signs the user in',
      (tester) async {
    final client = _FakeClient();
    await pumpApp(tester, client);

    await tester.tap(find.widgetWithText(
        FilledButton, 'New to StockFlow? Create an account'));
    await tester.pumpAndSettle();

    expect(find.text('Create your account'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(0), 'New User');
    await tester.enterText(
        find.byType(TextFormField).at(1), 'new@stockflow.io');
    await tester.enterText(find.byType(TextFormField).at(2), 'S3curePass!');
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('Here is your stock overview.'), findsOneWidget);
    expect(
      client.requests.any((r) => r.url.path == '/api/auth/register'),
      isTrue,
    );
  });

  testWidgets('restores a saved token and skips the login screen', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'stockflow_jwt_token': 'saved-token',
    });
    final client = _FakeClient();
    await pumpApp(tester, client);

    expect(find.text('Welcome back'), findsNothing);
    expect(find.text('Here is your stock overview.'), findsOneWidget);
    expect(
        client.requests.any((r) => r.url.path == '/api/auth/me'), isTrue);
  });

  testWidgets('routes ADMIN accounts to the admin dashboard with a users tab',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'stockflow_jwt_token': 'saved-token',
    });
    final client = _FakeClient(userRole: 'ADMIN');
    await pumpApp(tester, client);

    expect(find.text('Here is your stock overview.'), findsNothing);
    expect(find.text('ADMIN CONTROL CENTER'), findsOneWidget);
    expect(find.widgetWithText(NavigationDestination, 'Users'), findsOneWidget);

    await tester.tap(find.widgetWithText(NavigationDestination, 'Users'));
    await tester.pumpAndSettle();
    expect(find.text('admin@stockflow.io'), findsOneWidget);
    expect(
        client.requests.any((r) => r.url.path == '/api/users'), isTrue);
  });

  testWidgets('scans a barcode and posts a stock movement', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues(<String, Object>{
      'stockflow_jwt_token': 'saved-token',
    });
    final client = _FakeClient();
    await pumpApp(tester, client);

    await tester.tap(find.widgetWithText(NavigationDestination, 'Scan'));
    await tester.pumpAndSettle();

    await tester.enterText(
        find.byType(TextField).first, '616110001001');
    await tester.tap(find.byIcon(Icons.search_rounded));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('Coca-Cola 500ml'), findsOneWidget);
    expect(find.text('Available stock'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Stock in').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save change'));
    await tester.pump();
    await tester.pumpAndSettle();

    final movementRequest = client.requests.firstWhere(
      (r) => r.url.path == '/api/movements' && r.method == 'POST',
    );
    final sentBody = (movementRequest as http.Request).body;
    expect(sentBody, contains('"productId":"p1"'));
    expect(sentBody, contains('"action":"in"'));
    expect(sentBody, contains('"quantity":1'));
    expect(client.products.first['qty'], 49);
  });

  testWidgets('blocks over-quantity stock out and can undo a stock change',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues(<String, Object>{
      'stockflow_jwt_token': 'saved-token',
    });
    final client = _FakeClient();
    await pumpApp(tester, client);

    await tester.tap(find.widgetWithText(NavigationDestination, 'Stock'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Coca-Cola 500ml'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Stock out'));
    await tester.pumpAndSettle();

    final amountField = find.descendant(
        of: find.byType(Dialog), matching: find.byType(TextFormField)).first;

    // More than the 48 available units is rejected on the amount field.
    await tester.enterText(amountField, '999');
    await tester.tap(find.widgetWithText(FilledButton, 'Save change'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Cannot issue 999 units'), findsOneWidget);
    expect(
        client.requests
            .where((r) => r.url.path == '/api/movements' && r.method == 'POST')
            .length,
        0);

    // A valid stock-out posts, then Undo reverses it.
    await tester.enterText(amountField, '2');
    await tester.tap(find.widgetWithText(FilledButton, 'Save change'));
    // Pump a few short frames so the snackbar is still visible (pumpAndSettle
    // would advance time far enough to dismiss it).
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(client.products.first['qty'], 46);
    final undo = tester.widget<SnackBarAction>(
        find.widgetWithText(SnackBarAction, 'Undo'));
    undo.onPressed();
    await tester.pumpAndSettle();
    expect(client.products.first['qty'], 48);
  });

  testWidgets('shows a clear error when the backend is offline', (tester) async {
    final client = _FakeClient(fail: true);
    await pumpApp(tester, client);

    await fillLogin(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.textContaining('Cannot reach the backend'), findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('biometric sign-in degrades gracefully without hardware support',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final client = _FakeClient();
    await pumpApp(tester, client);

    final button = find.widgetWithText(
        OutlinedButton, 'Sign in with Face ID / Fingerprint');
    expect(button, findsOneWidget);

    await tester.tap(button);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();

    expect(
      find.text(
        'Biometric login is not supported on this device. Please use your password.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('Settings exposes the Enable Biometric Login toggle', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'stockflow_jwt_token': 'saved-token',
    });
    await pumpApp(tester, _FakeClient());

    await tester.tap(find.widgetWithText(NavigationDestination, 'Settings'));
    await tester.pumpAndSettle();

    expect(find.text('Enable Biometric Login'), findsOneWidget);
    expect(find.byType(SwitchListTile), findsOneWidget);
  });

  test('hybrid WebAuthn login posts the exact mock assertion and saves the JWT',
      () async {
    final client = _FakeClient();
    final api = ApiService(client: client);

    final result = await api.webauthnLoginWithBiometrics(
      authenticate: () async => true,
    );

    expect(result.token, 'webauthn-token');
    expect(api.token, 'webauthn-token');
    expect(
      client.requests.map((r) => r.url.path),
      contains('/api/auth/webauthn/login/options'),
    );

    final sent = client.webAuthnVerifyBody!;
    expect(sent['challengeId'], 'challenge-1');
    final response = sent['response'] as Map<String, dynamic>;
    expect(response['id'], 'credential-1');
    expect(response['rawId'], 'credential-1');
    expect(response['type'], 'public-key');
    expect(response['clientExtensionResults'], isEmpty);
    final inner = response['response'] as Map<String, dynamic>;
    expect(
      utf8.decode(base64Url.decode(inner['clientDataJSON'] as String)),
      'client-data',
    );
    expect(
      utf8.decode(base64Url.decode(inner['authenticatorData'] as String)),
      'authenticator-data',
    );
    expect(
      utf8.decode(base64Url.decode(inner['signature'] as String)),
      'signature',
    );
  });

  test('WebAuthn registration posts the attestation payload', () async {
    final client = _FakeClient();
    final api = ApiService(client: client);

    await api.webauthnRegisterWithBiometrics(authenticate: () async => true);

    final sent = client.webAuthnRegisterBody!;
    expect(sent['challengeId'], 'register-challenge');
    final response = sent['response'] as Map<String, dynamic>;
    expect(response['id'], 'credential-1');
    expect(response['rawId'], 'credential-1');
    expect(response['type'], 'public-key');
    expect(response['clientExtensionResults'], isEmpty);
    final inner = response['response'] as Map<String, dynamic>;
    expect(
      utf8.decode(base64Url.decode(inner['clientDataJSON'] as String)),
      'client-data',
    );
    expect(
      utf8.decode(base64Url.decode(inner['attestationObject'] as String)),
      'attestation',
    );
    expect(inner['transports'], <String>['internal']);
    expect(inner.containsKey('signature'), isFalse);
    expect(inner.containsKey('authenticatorData'), isFalse);
  });

  test('voice commands parse into the three supported intents', () {
    final search = VoiceCommand.parse('Search for Wireless Mouse');
    expect(search.kind, VoiceCommandKind.search);
    expect(search.item, 'wireless mouse');

    final add = VoiceCommand.parse('Add 20 units of Wireless Mouse.');
    expect(add.kind, VoiceCommandKind.addStock);
    expect(add.amount, 20);
    expect(add.item, 'wireless mouse');

    final low = VoiceCommand.parse('What is low on stock?');
    expect(low.kind, VoiceCommandKind.lowStock);

    expect(VoiceCommand.parse('dance').kind, VoiceCommandKind.unknown);
  });

  testWidgets('typed command drives the inventory search field', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues(<String, Object>{
      'stockflow_jwt_token': 'saved-token',
    });
    await pumpApp(tester, _FakeClient());

    await tester.tap(find.bySemanticsLabel('Type a voice command'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
          of: find.byType(AlertDialog), matching: find.byType(TextFormField)),
      'Search for mouse',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Run command'));
    await tester.pumpAndSettle();

    final searchField = find.descendant(
      of: find.byType(InventoryScreen),
      matching: find.byType(TextFormField),
    ).first;
    expect(tester.widget<TextFormField>(searchField).controller!.text, 'mouse');
  });

  test('hybrid WebAuthn login reports a cancelled biometric prompt', () async {
    final api = ApiService(client: _FakeClient());
    await expectLater(
      api.webauthnLoginWithBiometrics(authenticate: () async => false),
      throwsA(isA<BiometricAuthException>()),
    );
  });

  testWidgets('USER can open Add Stock, validate stock out and record a movement',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues(<String, Object>{
      'stockflow_jwt_token': 'saved-token',
    });
    final client = _FakeClient();
    await pumpApp(tester, client);

    // Home screen quick action is available to a normal USER.
    await tester.tap(find.descendant(
        of: find.byType(DashboardScreen), matching: find.text('Add stock')));
    await tester.pumpAndSettle();
    expect(find.text('Record a stock movement'), findsOneWidget);

    await tester.tap(find.text('Tap to select a product'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'BEV-001');
    await tester.pump();
    await tester.tap(find.text('Coca-Cola 500ml').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('48 units available'), findsOneWidget);

    await tester.tap(find.text('Stock Out'));
    await tester.pump();
    final quantityField = find.byType(TextFormField).first;

    // Over-quantity stock out is rejected before any request is sent.
    await tester.enterText(quantityField, '999');
    await tester.tap(find.widgetWithText(FilledButton, 'Record movement'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Only 48 units are available'), findsOneWidget);
    expect(
        client.requests
            .where((r) => r.url.path == '/api/movements' && r.method == 'POST')
            .length,
        0);

    await tester.enterText(quantityField, '5');
    await tester.enterText(find.byType(TextFormField).last, 'Damaged Units');
    await tester.tap(find.widgetWithText(FilledButton, 'Record movement'));
    await tester.pumpAndSettle();

    final movementRequest = client.requests.firstWhere(
      (r) => r.url.path == '/api/movements' && r.method == 'POST',
    );
    final sentBody = (movementRequest as http.Request).body;
    expect(sentBody, contains('"productId":"p1"'));
    expect(sentBody, contains('"action":"out"'));
    expect(sentBody, contains('"quantity":5'));
    expect(sentBody, contains('"note":"Damaged Units"'));
    expect(client.products.first['qty'], 43);
    // The controller refreshed, so the selected product shows the new balance.
    expect(find.textContaining('43 units available'), findsOneWidget);
  });

  testWidgets('ADMIN has an Add Stock action on the dashboard', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues(<String, Object>{
      'stockflow_jwt_token': 'saved-token',
    });
    await pumpApp(tester, _FakeClient(userRole: 'ADMIN'));

    expect(find.text('ADMIN CONTROL CENTER'), findsOneWidget);
    await tester.tap(find.descendant(
        of: find.byType(AdminDashboardScreen),
        matching: find.text('Add stock')));
    await tester.pumpAndSettle();
    expect(find.text('Record a stock movement'), findsOneWidget);
  });

  testWidgets('Settings shows the signed-in profile, role badge and logout',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues(<String, Object>{
      'stockflow_jwt_token': 'saved-token',
    });
    await pumpApp(tester, _FakeClient());

    await tester.tap(find.widgetWithText(NavigationDestination, 'Settings'));
    await tester.pumpAndSettle();

    expect(find.text('StockFlow User'), findsOneWidget);
    expect(find.text('user@stockflow.io'), findsOneWidget);
    expect(find.widgetWithText(StatusPill, 'USER'), findsOneWidget);
    expect(find.text('Admin mode is active'), findsNothing);
    expect(find.widgetWithText(AppButton, 'Log out'), findsOneWidget);

    await tester.tap(find.widgetWithText(AppButton, 'Log out'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('ADMIN can promote and demote users from Settings', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues(<String, Object>{
      'stockflow_jwt_token': 'saved-token',
    });
    final client = _FakeClient(userRole: 'ADMIN');
    await pumpApp(tester, client);

    await tester.tap(find.widgetWithText(NavigationDestination, 'Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Admin mode is active'), findsOneWidget);

    await tester.tap(find.widgetWithText(AppButton, 'Manage users & roles'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);

    await tester.tap(find.widgetWithText(AppButton, 'Promote'));
    await tester.pumpAndSettle();

    final promote = client.requests.firstWhere(
      (r) => r.url.path == '/api/users/u2/role' && r.method == 'PUT',
    ) as http.Request;
    expect(promote.body, contains('"role":"ADMIN"'));

    final tile = find.ancestor(
      of: find.text('admin@stockflow.io'),
      matching: find.byType(Panel),
    );
    expect(
      find.descendant(
          of: tile, matching: find.widgetWithText(StatusPill, 'ADMIN')),
      findsOneWidget,
    );

    await tester.tap(find.descendant(
      of: tile,
      matching: find.widgetWithText(AppButton, 'Demote'),
    ));
    await tester.pumpAndSettle();
    final demote = client.requests
        .where((r) => r.url.path == '/api/users/u2/role' && r.method == 'PUT')
        .last as http.Request;
    expect(demote.body, contains('"role":"USER"'));
  });

  testWidgets('refreshing an upgraded role reveals admin controls immediately',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'stockflow_jwt_token': 'saved-token',
    });
    final client = _FakeClient();
    await pumpApp(tester, client);

    expect(find.widgetWithText(NavigationDestination, 'Users'), findsNothing);

    await tester.tap(find.widgetWithText(NavigationDestination, 'Settings'));
    await tester.pumpAndSettle();

    // An administrator promoted this account elsewhere; the next refresh
    // must swap the role-dependent UI without a new login.
    client.userRole = 'ADMIN';
    await tester.tap(find.widgetWithText(AppButton, 'Refresh my role'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(NavigationDestination, 'Users'), findsOneWidget);
    expect(find.text('Admin mode is active'), findsOneWidget);

    await tester.tap(find.widgetWithText(NavigationDestination, 'Home'));
    await tester.pumpAndSettle();
    expect(find.text('ADMIN CONTROL CENTER'), findsOneWidget);
  });
}
