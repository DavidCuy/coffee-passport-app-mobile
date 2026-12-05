import 'dart:convert';

import 'package:http/http.dart' as http;

import '../auth/auth_bootstrap.dart';
import '../auth/auth_repository.dart';
import '../config/env.dart';

/// Excepción de red/API genérica usada por los repositorios de las
/// distintas features. Guarda el status code (si lo hay) para que la
/// UI pueda distinguir, por ejemplo, un 404 de un timeout.
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => 'ApiException($statusCode): $message';
}

/// La sesión caducó y no se pudo refrescar: la UI debe llevar al login.
class SessionExpiredException extends ApiException {
  SessionExpiredException() : super('Sesión expirada', statusCode: 401);
}

/// Cliente HTTP compartido para hablar con `coffee-passport-backend`.
///
/// Responsabilidad única: apuntar a [Env.apiBaseUrl] y adjuntar la
/// identidad que entrega [AuthRepository] (`Authorization: Bearer`
/// con el access token en modo Cognito; `X-Auth-User-Sub` solo en
/// `dev-bypass`). Ante un 401 refresca credenciales y reintenta una
/// vez; si vuelve a fallar emite sesión expirada.
///
/// Vive en `lib/core/` (no dentro de una sola feature) porque tanto
/// `passport`, `scan` como `shop_directory` lo necesitan por igual —
/// exactamente el caso que `ARCHITECTURE.md` describe como el momento
/// correcto para poblar `core/`.
class ApiClient {
  ApiClient({
    http.Client? httpClient,
    AuthRepository? authRepository,
    String? authMode,
    this.onSessionExpired,
  }) : _httpClient = httpClient ?? http.Client(),
       _auth = authRepository ?? createAuthRepository(),
       _authMode = authMode ?? Env.authMode;

  final http.Client _httpClient;
  final AuthRepository _auth;
  final String _authMode;

  /// Se invoca (una vez por request) cuando la sesión caducó y no se pudo
  /// refrescar; la app cierra sesión y lleva al login. Es el único punto
  /// donde se captura [SessionExpiredException] de forma centralizada: la
  /// excepción igual se relanza para que el caller corte su flujo.
  final void Function()? onSessionExpired;

  Uri _resolve(String path, [Map<String, dynamic>? queryParameters]) {
    final base = Uri.parse(Env.apiBaseUrl);
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return base.replace(
      path: '${base.path}$normalizedPath',
      queryParameters: queryParameters?.map(
        (key, value) => MapEntry(key, value?.toString()),
      ),
    );
  }

  Future<Map<String, String>> _headers({bool withJsonBody = false}) async {
    final String? token;
    try {
      token = await _auth.currentAccessToken();
    } on AuthException catch (e) {
      if (e.code == AuthErrorCode.network) {
        throw ApiException('No se pudo conectar para validar la sesión');
      }
      throw SessionExpiredException();
    }
    // Sin token no se pega al backend: la sesión no existe o caducó.
    if (token == null) throw SessionExpiredException();
    return {
      if (_authMode == Env.modeDevBypass)
        'X-Auth-User-Sub': token
      else
        'Authorization': 'Bearer $token',
      if (withJsonBody) 'Content-Type': 'application/json',
    };
  }

  /// Envía el request; ante 401 refresca y reintenta una vez. Si el
  /// reintento también da 401 lanza [SessionExpiredException] (la UI
  /// debe cerrar sesión y llevar al login).
  Future<http.Response> _send(
    Future<http.Response> Function(Map<String, String> headers) request, {
    bool withJsonBody = false,
  }) async {
    try {
      var response = await request(await _headers(withJsonBody: withJsonBody));
      if (response.statusCode == 401 && _authMode != Env.modeDevBypass) {
        final auth = _auth;
        if (auth is TokenRefresher) {
          try {
            await (auth as TokenRefresher).forceRefresh();
          } on AuthException {
            throw SessionExpiredException();
          }
        }
        response = await request(await _headers(withJsonBody: withJsonBody));
        if (response.statusCode == 401) throw SessionExpiredException();
      }
      return response;
    } on SessionExpiredException {
      onSessionExpired?.call();
      rethrow;
    } on ApiException {
      rethrow;
    } on Exception catch (e) {
      throw ApiException('No se pudo conectar con el backend: $e');
    }
  }

  /// GET a [path] del backend. Regresa el body ya decodificado como
  /// JSON (`Map` o `List`, según lo que responda el endpoint).
  ///
  /// A diferencia de `post`/`patch`/`delete` (que devuelven
  /// [ApiResponse] con el status code para que el repositorio decida,
  /// caso `POST /scan` con su 409 con significado propio), ningún
  /// endpoint GET actual del backend usa un status de error con un
  /// body que el cliente deba interpretar — así que acá sí se lanza
  /// [ApiException] (con [ApiException.statusCode]) para cualquier
  /// respuesta fuera de 2xx, usando el `message` del body si viene.
  /// Bug real encontrado por QA Mobile (caso DIR-07): sin este check,
  /// un 404 con body JSON válido (`{"message": "..."}`) se devolvía
  /// como si fuera éxito, y `ShopRepositoryImpl.getShopById` armaba una
  /// `Shop` fantasma en vez de detectar el 404.
  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    final uri = _resolve(path, query);
    final response = await _send((h) => _httpClient.get(uri, headers: h));
    final decoded = _decode(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = (decoded is Map && decoded['message'] is String)
          ? decoded['message'] as String
          : 'Error del backend';
      throw ApiException(message, statusCode: response.statusCode);
    }
    return decoded;
  }

  /// POST a [path] con [body] serializado a JSON.
  Future<ApiResponse> post(String path, {Object? body}) async {
    final uri = _resolve(path);
    final response = await _send(
      (h) => _httpClient.post(
        uri,
        headers: h,
        body: body == null ? null : jsonEncode(body),
      ),
      withJsonBody: true,
    );
    final decoded = _decode(response, allowEmptyOn2xx: true);
    return ApiResponse(statusCode: response.statusCode, body: decoded);
  }

  /// PATCH a [path] con [body] serializado a JSON.
  ///
  /// Usado por `shop_directory` para `PATCH /shops/{id}/reviews/mine`
  /// (editar la reseña propia — ver `API endpoints.md` del vault).
  Future<ApiResponse> patch(String path, {Object? body}) async {
    final uri = _resolve(path);
    final response = await _send(
      (h) => _httpClient.patch(
        uri,
        headers: h,
        body: body == null ? null : jsonEncode(body),
      ),
      withJsonBody: true,
    );
    final decoded = _decode(response, allowEmptyOn2xx: true);
    return ApiResponse(statusCode: response.statusCode, body: decoded);
  }

  /// DELETE a [path]. Usado por `shop_directory` para
  /// `DELETE /shops/{id}/favorite` y `DELETE /shops/{id}/reviews/mine`.
  Future<ApiResponse> delete(String path) async {
    final uri = _resolve(path);
    final response = await _send((h) => _httpClient.delete(uri, headers: h));
    final decoded = _decode(response, allowEmptyOn2xx: true);
    return ApiResponse(statusCode: response.statusCode, body: decoded);
  }

  dynamic _decode(http.Response response, {bool allowEmptyOn2xx = false}) {
    if (response.body.isEmpty) {
      if (allowEmptyOn2xx &&
          response.statusCode >= 200 &&
          response.statusCode < 300) {
        return null;
      }
      throw ApiException(
        'Respuesta vacía del backend',
        statusCode: response.statusCode,
      );
    }
    try {
      return jsonDecode(response.body);
    } on FormatException catch (e) {
      throw ApiException(
        'Respuesta del backend no es JSON válido: $e',
        statusCode: response.statusCode,
      );
    }
  }

  void close() => _httpClient.close();
}

/// Envuelve el status code + body decodificado de una respuesta POST,
/// para que el repositorio pueda inspeccionar ambos (necesario para
/// `POST /scan`, donde el status code distingue casos como
/// `out_of_range` de `success`).
class ApiResponse {
  ApiResponse({required this.statusCode, required this.body});

  final int statusCode;
  final dynamic body;

  bool get isSuccessStatus => statusCode >= 200 && statusCode < 300;
}
