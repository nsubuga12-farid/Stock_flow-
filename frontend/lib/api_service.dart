import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

/// Raised when the native biometric prompt is cancelled or fails, so the UI
/// can tell it apart from a backend rejection of the WebAuthn payload.
class BiometricAuthException implements Exception {
  final String message;

  const BiometricAuthException(this.message);

  @override
  String toString() => message;
}

DateTime? _parseDate(dynamic value) => value == null
    ? null
    : DateTime.tryParse(value.toString());

Map<String, dynamic> _mapOf(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return <String, dynamic>{};
}

double _doubleOf(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}

int _intOf(dynamic value) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

String _roleOf(dynamic value) =>
    value?.toString().trim().toUpperCase() == 'ADMIN' ? 'ADMIN' : 'USER';

/// Decodes the payload segment of a JWT (no signature verification is done
/// here - the backend verifies the signature on every request).
Map<String, dynamic> decodeJwt(String token) {
  final parts = token.split('.');
  if (parts.length < 2) return <String, dynamic>{};
  try {
    final normalized = base64Url.normalize(parts[1]);
    final decoded = utf8.decode(base64Url.decode(normalized));
    final value = jsonDecode(decoded);
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
  } on FormatException {
    // A malformed token is treated as having no claims.
  }
  return <String, dynamic>{};
}

class AuthResult {
  final String token;
  final String id;
  final String name;
  final String email;
  final String role;
  final String? avatarUrl;
  final Map<String, dynamic> claims;

  const AuthResult({
    required this.token,
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.avatarUrl,
    this.claims = const <String, dynamic>{},
  });

  factory AuthResult.fromPayload(
    Map<String, dynamic> payload,
    String fallbackEmail,
  ) {
    final token = payload['token']?.toString() ?? '';
    if (token.isEmpty) {
      throw const ApiException('The server did not return an access token.');
    }
    final user = _mapOf(payload['user']);
    final decoded = decodeJwt(token);
    return AuthResult(
      token: token,
      id: user['id']?.toString() ?? decoded['sub']?.toString() ?? '',
      name: user['name']?.toString() ?? 'StockFlow User',
      email: user['email']?.toString() ?? fallbackEmail,
      // The token may carry a role claim; the server-provided user role is
      // authoritative because it is re-read from the database on every call.
      role: _roleOf(user['role'] ?? decoded['role']),
      avatarUrl: user['avatarUrl']?.toString(),
      claims: decoded,
    );
  }

  bool get isAdmin => role == 'ADMIN';

  /// Returns a copy with a refreshed role (the rest of the session is stable).
  AuthResult copyWith({
    String? role,
    String? name,
    String? email,
    String? avatarUrl,
  }) =>
      AuthResult(
        token: token,
        id: id,
        name: name ?? this.name,
        email: email ?? this.email,
        role: role ?? this.role,
        avatarUrl: avatarUrl ?? this.avatarUrl,
        claims: claims,
      );

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p.isEmpty ? '' : p[0]).join().toUpperCase();
  }
}

class AppUser {
  final String id;
  final String name;
  final String email;
  final String role;
  final String? avatarUrl;
  final DateTime? createdAt;

  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.avatarUrl,
    this.createdAt,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? 'Unknown user',
        email: json['email']?.toString() ?? '',
        role: _roleOf(json['role']),
        avatarUrl: json['avatarUrl']?.toString(),
        createdAt: _parseDate(json['createdAt']),
      );

  bool get isAdmin => role == 'ADMIN';
}

class Product {
  final String id;
  final String name;
  final String sku;
  final String barcode;
  final int qty;
  final int reorderLevel;
  final double costPrice;
  final double sellingPrice;
  final String category;
  final String imageUrl;

  const Product({
    required this.id,
    required this.name,
    required this.sku,
    required this.barcode,
    required this.qty,
    required this.reorderLevel,
    required this.costPrice,
    required this.sellingPrice,
    required this.category,
    this.imageUrl = '',
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    final name = json['name']?.toString() ?? 'Untitled product';
    final sku = json['sku']?.toString() ?? '';
    final category = _categoryFor(name, sku);
    return Product(
      id: json['id']?.toString() ?? '',
      name: name,
      sku: sku,
      barcode: json['barcode']?.toString() ?? '',
      qty: _intOf(json['qty']),
      reorderLevel: _intOf(json['reorderLevel']),
      costPrice: _doubleOf(json['costPrice']),
      sellingPrice: _doubleOf(json['sellingPrice']),
      category: category,
      imageUrl: json['imageUrl']?.toString() ?? '',
    );
  }

  String get status => qty <= 0 ? 'out' : qty <= reorderLevel ? 'low' : 'healthy';
  double get stockValue => qty * costPrice;
  double get margin => sellingPrice - costPrice;
  bool get hasPhoto => imageUrl.isNotEmpty;

  Product copyWith({
    String? name,
    String? sku,
    String? barcode,
    int? qty,
    int? reorderLevel,
    double? costPrice,
    double? sellingPrice,
    String? category,
    String? imageUrl,
  }) =>
      Product(
        id: id,
        name: name ?? this.name,
        sku: sku ?? this.sku,
        barcode: barcode ?? this.barcode,
        qty: qty ?? this.qty,
        reorderLevel: reorderLevel ?? this.reorderLevel,
        costPrice: costPrice ?? this.costPrice,
        sellingPrice: sellingPrice ?? this.sellingPrice,
        category: category ?? this.category,
        imageUrl: imageUrl ?? this.imageUrl,
      );
}

class StockMovement {
  final String id;
  final String productId;
  final String productName;
  final String action;
  final int quantity;
  final String note;
  final DateTime createdAt;
  final bool synced;

  const StockMovement({
    required this.id,
    required this.productId,
    required this.productName,
    required this.action,
    required this.quantity,
    required this.note,
    required this.createdAt,
    required this.synced,
  });

  factory StockMovement.fromJson(Map<String, dynamic> json) {
    final nested = _mapOf(json['product']);
    final rawAction = json['action']?.toString().toLowerCase() ?? 'in';
    final action = switch (rawAction) {
      'in' => 'Stock in',
      'out' => 'Stock out',
      _ => json['action']?.toString() ?? 'Stock in',
    };
    final rawQuantity = _intOf(json['quantity']);
    return StockMovement(
      id: json['id']?.toString() ?? '',
      productId: json['productId']?.toString() ?? '',
      productName: nested['name']?.toString() ?? 'Unknown product',
      action: action,
      quantity: rawAction == 'out' ? -rawQuantity : rawQuantity,
      note: json['note']?.toString() ?? '',
      createdAt: _parseDate(json['createdAt']) ?? DateTime.now(),
      synced: true,
    );
  }
}

String _categoryFor(String name, String sku) {
  final text = '$name $sku'.toLowerCase();
  if (text.contains(RegExp(
      r'mouse|keyboard|monitor|cable|hub|charger|phone|laptop|electronic'))) {
    return 'Electronics';
  }
  if (text.contains(RegExp(r'water|drink|soda|coffee|juice|beverage|coca'))) {
    return 'Beverages';
  }
  if (text.contains(RegExp(r'chips|snack|biscuit|candy|chocolate'))) {
    return 'Snacks';
  }
  if (text.contains(RegExp(r'book|notebook|pen|paper|stationery|pencil'))) {
    return 'Stationery';
  }
  return 'General';
}

class ApiService {
  /// StockFlow backend. The app talks to this server for auth, products,
  /// movements, users and product photo uploads.
  static const String defaultBaseUrl = 'http://localhost:3001';
  static const String _tokenKey = 'stockflow_jwt_token';

  final String baseUrl;
  final http.Client _client;
  String? _token;

  ApiService({this.baseUrl = defaultBaseUrl, http.Client? client})
      : _client = client ?? http.Client();

  String? get token => _token;
  bool get isAuthenticated => _token != null && _token!.isNotEmpty;

  /// Turns a backend path such as `/uploads/photo.jpg` into a loadable URL.
  String? resolveUrl(String? path) {
    if (path == null || path.isEmpty) return null;
    if (path.startsWith('http://') || path.startsWith('https://')) return path;
    if (path.startsWith('/')) return '$baseUrl$path';
    return '$baseUrl/$path';
  }

  Future<String?> loadToken() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString(_tokenKey);
    return _token;
  }

  Future<void> clearToken() async {
    _token = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
  }

  Future<void> _persistToken(String value) async {
    _token = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, value);
  }

  Map<String, dynamic> _parseResponse(http.Response response) {
    if (response.statusCode == 204) return <String, dynamic>{};

    Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw ApiException(
        'Invalid response from the server (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }
    if (decoded is! Map<String, dynamic>) {
      throw const ApiException('Unexpected response from the server.');
    }
    final success = decoded['success'] == true &&
        response.statusCode >= 200 &&
        response.statusCode < 300;
    if (!success) {
      final error = _mapOf(decoded['error']);
      final message = error['message']?.toString() ??
          'Request failed (HTTP ${response.statusCode}).';
      throw ApiException(message, statusCode: response.statusCode);
    }
    return decoded;
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final headers = <String, String>{'Accept': 'application/json'};
    if (body != null) headers['Content-Type'] = 'application/json';
    if (isAuthenticated) headers['Authorization'] = 'Bearer $_token';

    final request = http.Request(method, uri)
      ..headers.addAll(headers)
      ..body = body == null ? '' : jsonEncode(body);

    late final http.Response response;
    try {
      response = await http.Response.fromStream(await _client.send(request))
          .timeout(const Duration(seconds: 12));
    } on TimeoutException {
      throw const ApiException(
          'The server did not respond in time. Check that the backend is running.');
    } on SocketException {
      throw ApiException(
          'Cannot reach the backend at $baseUrl. Start the server and try again.');
    } on http.ClientException catch (error) {
      throw ApiException('Network error: ${error.message}');
    }
    return _parseResponse(response);
  }

  Future<Map<String, dynamic>> _upload(
    String path,
    String field,
    File file,
  ) async {
    final uri = Uri.parse('$baseUrl$path');
    final request = http.MultipartRequest('POST', uri)
      ..headers['Accept'] = 'application/json';
    if (isAuthenticated) request.headers['Authorization'] = 'Bearer $_token';

    final name = file.path.split(RegExp(r'[\\/]')).last;
    final extension = name.contains('.') ? name.split('.').last.toLowerCase() : '';
    final subtype = switch (extension) {
      'jpg' || 'jpeg' => 'jpeg',
      'png' => 'png',
      'webp' => 'webp',
      _ => 'octet-stream',
    };
    request.files.add(await http.MultipartFile.fromPath(
      field,
      file.path,
      filename: name,
      contentType: MediaType('image', subtype),
    ));

    late final http.Response response;
    try {
      final streamed = await _client.send(request).timeout(
            const Duration(seconds: 20),
          );
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw const ApiException('The image upload timed out. Try again.');
    } on SocketException {
      throw ApiException(
          'Cannot reach the backend at $baseUrl. Start the server and try again.');
    } on http.ClientException catch (error) {
      throw ApiException('Network error: ${error.message}');
    }
    return _parseResponse(response);
  }

  Future<AuthResult> login(String email, String password) async {
    final payload = await _request(
      'POST',
      '/api/auth/login',
      body: <String, dynamic>{'email': email.trim(), 'password': password},
    );
    final result = AuthResult.fromPayload(_mapOf(payload['data']), email.trim());
    await _persistToken(result.token);
    return result;
  }

  Future<AuthResult> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final payload = await _request(
      'POST',
      '/api/auth/register',
      body: <String, dynamic>{
        'name': name.trim(),
        'email': email.trim(),
        'password': password,
      },
    );
    final result =
        AuthResult.fromPayload(_mapOf(payload['data']), email.trim());
    await _persistToken(result.token);
    return result;
  }

  // ---------------------------------------------------------------------------
  // HYBRID BIOMETRIC / WEBAUTHN FLOW
  // ---------------------------------------------------------------------------

  /// Step 1: fetch the login challenge. The backend returns `challengeId`
  /// inside the standard `data` envelope.
  Future<String> webauthnLoginOptions() async {
    final payload = await _request('GET', '/api/auth/webauthn/login/options');
    return _challengeIdOf(payload);
  }

  /// Step 4: post the mock assertion and exchange it for a StockFlow session.
  Future<AuthResult> webauthnLoginVerify(String challengeId) async {
    final payload = await _request(
      'POST',
      '/api/auth/webauthn/login/verify',
      // TODO: Replace mock WebAuthn payload with a real platform authenticator plugin (e.g., `passkeys`) for production.
      body: _mockWebAuthnAssertion(challengeId),
    );
    final result = AuthResult.fromPayload(_mapOf(payload['data']), '');
    await _persistToken(result.token);
    return result;
  }

  /// Full hybrid flow: challenge -> native biometric prompt -> mock assertion
  /// -> JWT session. [authenticate] triggers `local_auth` and returns true only
  /// when the user is confirmed.
  Future<AuthResult> webauthnLoginWithBiometrics({
    required Future<bool> Function() authenticate,
  }) async {
    final challengeId = await webauthnLoginOptions(); // Step 1
    final authenticated = await _runBiometricPrompt(authenticate); // Step 2/3
    if (!authenticated) {
      throw const BiometricAuthException(
        'Biometric authentication was cancelled or failed. Please use your password.',
      );
    }
    return webauthnLoginVerify(challengeId); // Steps 4/5
  }

  /// Registers the (mock) credential after a successful biometric prompt, so
  /// Settings can mark biometric login as enabled only on backend success.
  Future<void> webauthnRegisterWithBiometrics({
    required Future<bool> Function() authenticate,
  }) async {
    final options = await _request('GET', '/api/auth/webauthn/register/options');
    final challengeId = _challengeIdOf(options);
    final authenticated = await _runBiometricPrompt(authenticate);
    if (!authenticated) {
      throw const BiometricAuthException(
        'Biometric authentication was cancelled or failed. Please try again.',
      );
    }
    await _request(
      'POST',
      '/api/auth/webauthn/register/verify',
      // TODO: Replace mock WebAuthn payload with a real platform authenticator plugin (e.g., `passkeys`) for production.
      body: _mockWebAuthnRegistration(challengeId),
    );
  }

  /// Separated so a platform error and a simple cancellation produce the same
  /// graceful, password-friendly failure path.
  Future<bool> _runBiometricPrompt(
    Future<bool> Function() authenticate,
  ) async {
    try {
      return await authenticate();
    } catch (_) {
      return false;
    }
  }

  static String _challengeIdOf(Map<String, dynamic> payload) {
    final data = _mapOf(payload['data']);
    final challengeId = data['challengeId']?.toString() ??
        payload['challengeId']?.toString() ??
        '';
    if (challengeId.isEmpty) {
      throw const ApiException(
        'The server did not return a WebAuthn challenge id.',
      );
    }
    return challengeId;
  }

  /// Exact login-assertion shape expected by the backend. All embedded
  /// strings are base64url encoded as required by the WebAuthn endpoints.
  static Map<String, dynamic> _mockWebAuthnAssertion(String challengeId) =>
      <String, dynamic>{
        'challengeId': challengeId,
        'response': <String, dynamic>{
          'id': 'credential-1',
          'rawId': 'credential-1',
          'type': 'public-key',
          'clientExtensionResults': <String, dynamic>{},
          'response': <String, dynamic>{
            'clientDataJSON': base64UrlEncode(utf8.encode('client-data')),
            'authenticatorData':
                base64UrlEncode(utf8.encode('authenticator-data')),
            'signature': base64UrlEncode(utf8.encode('signature')),
          },
        },
      };

  /// Registration uses an attestation object and transports instead of the
  /// login assertion's authenticator data / signature.
  static Map<String, dynamic> _mockWebAuthnRegistration(String challengeId) =>
      <String, dynamic>{
        'challengeId': challengeId,
        'response': <String, dynamic>{
          'id': 'credential-1',
          'rawId': 'credential-1',
          'type': 'public-key',
          'clientExtensionResults': <String, dynamic>{},
          'response': <String, dynamic>{
            'clientDataJSON': base64UrlEncode(utf8.encode('client-data')),
            'attestationObject': base64UrlEncode(utf8.encode('attestation')),
            'transports': <String>['internal'],
          },
        },
      };

  Future<AuthResult?> restoreSession() async {
    final stored = await loadToken();
    if (stored == null || stored.isEmpty) return null;
    try {
      final payload = await _request('GET', '/api/auth/me');
      final user = _mapOf(_mapOf(payload['data'])['user']);
      return AuthResult(
        token: stored,
        id: user['id']?.toString() ?? decodeJwt(stored)['sub']?.toString() ?? '',
        name: user['name']?.toString() ?? 'StockFlow User',
        email: user['email']?.toString() ?? '',
        role: _roleOf(user['role']),
        avatarUrl: user['avatarUrl']?.toString(),
        claims: decodeJwt(stored),
      );
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        await clearToken();
        return null;
      }
      rethrow;
    }
  }

  /// Re-reads the signed-in account from the database. Used by Settings to
  /// refresh the role after another administrator changes it.
  Future<AppUser> getCurrentUser() async {
    final payload = await _request('GET', '/api/auth/me');
    return AppUser.fromJson(_mapOf(_mapOf(payload['data'])['user']));
  }

  Future<List<AppUser>> getUsers() async {
    final payload = await _request('GET', '/api/users');
    final data = _mapOf(payload['data']);
    final list = data['users'] ?? payload['users'];
    if (list is! List) {
      throw const ApiException('The server did not return a user list.');
    }
    return list
        .whereType<Map<String, dynamic>>()
        .map(AppUser.fromJson)
        .toList();
  }

  /// Promotes a USER to ADMIN or demotes an ADMIN back to USER.
  /// The backend enforces ADMIN-only access and rejects self role changes.
  Future<AppUser> updateUserRole(String id, String role) async {
    final normalized = role.trim().toUpperCase();
    if (normalized != 'ADMIN' && normalized != 'USER') {
      throw const ApiException('Role must be ADMIN or USER.');
    }
    final payload = await _request(
      'PUT',
      '/api/users/${Uri.encodeComponent(id)}/role',
      body: <String, dynamic>{'role': normalized},
    );
    return AppUser.fromJson(_mapOf(_mapOf(payload['data'])['user']));
  }

  Future<List<Product>> getProducts({String search = ''}) async {
    final products = <Product>[];
    var page = 1;
    while (true) {
      final query = <String, String>{
        'page': '$page',
        'limit': '100',
        'sort': 'name_asc',
      };
      if (search.trim().isNotEmpty) query['search'] = search.trim();
      final uri = Uri.parse('$baseUrl/api/products').replace(queryParameters: query);
      final payload = await _request('GET', uri.path + (uri.hasQuery ? '?${uri.query}' : ''));
      final batch = payload['products'] as List<dynamic>? ?? const <dynamic>[];
      products.addAll(batch.whereType<Map<String, dynamic>>().map(Product.fromJson));
      final meta = _mapOf(payload['meta']);
      if (meta['hasNext'] != true || batch.isEmpty) break;
      page++;
    }
    return products;
  }

  Future<Product?> getProductByBarcode(String barcode) async {
    if (barcode.trim().isEmpty) return null;
    final encoded = Uri.encodeComponent(barcode.trim());
    try {
      final payload = await _request('GET', '/api/products/scan/$encoded');
      return Product.fromJson(_mapOf(_mapOf(payload['data'])['product']));
    } on ApiException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<Product?> lookupProduct(String code) async {
    final term = code.trim();
    if (term.isEmpty) return null;
    final byBarcode = await getProductByBarcode(term);
    if (byBarcode != null) return byBarcode;
    final matches = await getProducts(search: term);
    final lowered = term.toLowerCase();
    for (final product in matches) {
      if (product.sku.toLowerCase() == lowered ||
          product.name.toLowerCase() == lowered) {
        return product;
      }
    }
    return matches.isEmpty ? null : matches.first;
  }

  Future<List<StockMovement>> getMovements({String? productId}) async {
    final movements = <StockMovement>[];
    var page = 1;
    while (true) {
      final query = <String, String>{
        'page': '$page',
        'limit': '100',
        'sort': 'createdAt_desc',
      };
      if (productId != null && productId.isNotEmpty) {
        query['productId'] = productId;
      }
      final uri = Uri.parse('$baseUrl/api/movements').replace(queryParameters: query);
      final payload = await _request('GET', uri.path + (uri.hasQuery ? '?${uri.query}' : ''));
      final batch = payload['movements'] as List<dynamic>? ?? const <dynamic>[];
      movements.addAll(
          batch.whereType<Map<String, dynamic>>().map(StockMovement.fromJson));
      final meta = _mapOf(payload['meta']);
      if (meta['hasNext'] != true || batch.isEmpty) break;
      page++;
    }
    return movements;
  }

  Future<StockMovement> recordMovement({
    required String productId,
    required String action,
    required int quantity,
    String? note,
  }) async {
    if (action != 'in' && action != 'out') {
      throw const ApiException('Unsupported movement type.');
    }
    if (quantity <= 0) {
      throw const ApiException('Quantity must be greater than zero.');
    }
    final body = <String, dynamic>{
      'productId': productId,
      'action': action,
      'quantity': quantity,
    };
    if (note != null && note.trim().isNotEmpty) body['note'] = note.trim();
    final payload = await _request('POST', '/api/movements', body: body);
    return StockMovement.fromJson(_mapOf(_mapOf(payload['data'])['movement']));
  }

  Future<Product> createProduct({
    required String name,
    required String sku,
    String? barcode,
    required int qty,
    required int reorderLevel,
    required double costPrice,
    required double sellingPrice,
    String? imageUrl,
  }) async {
    final body = <String, dynamic>{
      'name': name.trim(),
      'sku': sku.trim(),
      'barcode': barcode == null || barcode.trim().isEmpty ? null : barcode.trim(),
      'qty': qty,
      'reorderLevel': reorderLevel,
      'costPrice': costPrice,
      'sellingPrice': sellingPrice,
    };
    if (imageUrl != null && imageUrl.isNotEmpty) body['imageUrl'] = imageUrl;
    final payload = await _request('POST', '/api/products', body: body);
    return Product.fromJson(_mapOf(_mapOf(payload['data'])['product']));
  }

  Future<Product> updateProduct(String id, Map<String, dynamic> changes) async {
    final payload =
        await _request('PATCH', '/api/products/$id', body: changes);
    return Product.fromJson(_mapOf(_mapOf(payload['data'])['product']));
  }

  Future<void> deleteProduct(String id) =>
      _request('DELETE', '/api/products/$id');

  /// Uploads a photo first and returns the URL to pass to createProduct.
  Future<String> uploadProductImage(File file) async {
    final payload = await _upload('/api/products/images', 'image', file);
    final url = _mapOf(payload['data'])['imageUrl']?.toString();
    if (url == null || url.isEmpty) {
      throw const ApiException('The server did not return an image URL.');
    }
    return url;
  }

  /// Uploads a photo and attaches it to an existing product in one call.
  Future<Product> uploadProductImageForProduct(String id, File file) async {
    final payload = await _upload('/api/products/$id/image', 'image', file);
    return Product.fromJson(_mapOf(_mapOf(payload['data'])['product']));
  }
}
