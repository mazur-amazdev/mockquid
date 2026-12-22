import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';

import '../domain/route_table.dart';

Middleware jsonContentType() {
  return (innerHandler) {
    return (request) async {
      final response = await innerHandler(request);
      if (response.headers.containsKey('content-type')) {
        return response;
      }
      return response.change(headers: {'content-type': 'application/json'});
    };
  };
}

/// Turns a [FormatException] thrown by a handler (invalid JSON body, wrong
/// field types) into `400 Bad Request` instead of an unhandled `500`.
Middleware badRequestOnFormatError() {
  return (innerHandler) {
    return (request) async {
      try {
        return await innerHandler(request);
      } on FormatException catch (error) {
        return badRequest(error.message);
      }
    };
  };
}

/// Protects the unauthenticated admin API against web pages open in the user's
/// browser.
///
/// - Requests with a foreign `Origin` are rejected (cross-site requests).
///   Loopback origins and the server's own origin are allowed; clients that
///   send no `Origin`, such as curl, are not affected.
/// - With [loopbackOnly], requests addressed to a host name other than
///   loopback are rejected too (DNS rebinding).
Middleware rejectForeignRequests({required bool loopbackOnly}) {
  return (innerHandler) {
    return (request) {
      final host = request.requestedUri.host;
      if (loopbackOnly && !_isLoopbackName(host)) {
        return forbidden('Host not allowed.');
      }
      final origin = request.headers['origin'];
      if (origin != null) {
        final originUri = Uri.tryParse(origin);
        final originHost = originUri?.host ?? '';
        final sameOrigin =
            originHost.isNotEmpty &&
            originUri!.authority == request.requestedUri.authority;
        if (!sameOrigin && !_isLoopbackName(originHost)) {
          return forbidden('Origin not allowed.');
        }
      }
      return innerHandler(request);
    };
  };
}

bool _isLoopbackName(String host) =>
    host == 'localhost' ||
    (InternetAddress.tryParse(host)?.isLoopback ?? false);

/// Reads the request body as a JSON object. Throws [FormatException] when the
/// body is not valid JSON.
Future<Map<String, dynamic>> readJson(Request request) async {
  final raw = await request.readAsString();
  if (raw.isEmpty) {
    return {};
  }
  final data = jsonDecode(raw);
  if (data is! Map<String, dynamic>) {
    return {};
  }
  return data;
}

Response badRequest(String message) {
  return Response(400, body: jsonEncode({'error': message}));
}

Response forbidden(String message) {
  return Response(403, body: jsonEncode({'error': message}));
}

Response serverError(String message) {
  return Response(500, body: jsonEncode({'error': message}));
}

class RequestContext {
  RequestContext({
    required this.pathParams,
    required this.queryParams,
    required this.headers,
    required this.body,
  });

  final Map<String, String> pathParams;
  final Map<String, String> queryParams;
  final Map<String, String> headers;
  final dynamic body;

  static Future<RequestContext> fromRequest(
    Request request,
    RouteMatch match,
  ) async {
    dynamic body;
    if (!request.isEmpty) {
      final raw = await request.readAsString();
      if (raw.isNotEmpty) {
        try {
          body = jsonDecode(raw);
        } catch (_) {
          body = raw;
        }
      }
    }
    return RequestContext(
      pathParams: match.pathParams,
      queryParams: request.url.queryParameters,
      headers: Map<String, String>.from(request.headers),
      body: body,
    );
  }
}
