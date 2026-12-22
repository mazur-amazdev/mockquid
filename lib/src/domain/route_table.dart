import 'models.dart';

class RouteTable {
  RouteTable(this.routes) : _matchOrder = _sortBySpecificity(routes);

  /// Routes in spec order (used for listing).
  final List<RouteSpec> routes;

  /// Routes ordered so that literal segments win over path parameters,
  /// e.g. `/users/me` is tried before `/users/{id}`.
  final List<RouteSpec> _matchOrder;

  static List<RouteSpec> _sortBySpecificity(List<RouteSpec> routes) {
    final indexed = routes.indexed.toList();
    indexed.sort((a, b) {
      final bySpecificity = _compareSpecificity(a.$2, b.$2);
      // Keep spec order for equally specific routes (stable sort).
      return bySpecificity != 0 ? bySpecificity : a.$1.compareTo(b.$1);
    });
    return [for (final entry in indexed) entry.$2];
  }

  /// Negative when [a] should be tried before [b]: at the first segment where
  /// one route has a literal and the other a parameter, the literal wins.
  static int _compareSpecificity(RouteSpec a, RouteSpec b) {
    final aParts = a.pathTemplate
        .split('/')
        .where((s) => s.isNotEmpty)
        .toList();
    final bParts = b.pathTemplate
        .split('/')
        .where((s) => s.isNotEmpty)
        .toList();
    // Routes with different segment counts never match the same path; ordering
    // by length first just keeps the comparator a consistent total order.
    if (aParts.length != bParts.length) {
      return aParts.length.compareTo(bParts.length);
    }
    for (var i = 0; i < aParts.length; i++) {
      final aParam = _isParam(aParts[i]);
      final bParam = _isParam(bParts[i]);
      if (aParam != bParam) {
        return aParam ? 1 : -1;
      }
    }
    return 0;
  }

  static bool _isParam(String segment) =>
      segment.startsWith('{') && segment.endsWith('}');

  RouteMatch? match(String method, String path) {
    for (final route in _matchOrder) {
      if (route.method.toUpperCase() != method.toUpperCase()) {
        continue;
      }
      final match = _matchTemplate(route.pathTemplate, path);
      if (match != null) {
        return RouteMatch(route, match);
      }
    }
    return null;
  }

  Map<String, String>? _matchTemplate(String template, String path) {
    final templateParts = _normalizePath(template).split('/');
    final pathParts = _normalizePath(path).split('/');
    if (templateParts.length != pathParts.length) {
      return null;
    }
    final params = <String, String>{};
    for (var i = 0; i < templateParts.length; i++) {
      final t = templateParts[i];
      final p = pathParts[i];
      if (_isParam(t)) {
        final name = t.substring(1, t.length - 1);
        params[name] = Uri.decodeComponent(p);
      } else if (t != p) {
        return null;
      }
    }
    return params;
  }

  String _normalizePath(String value) {
    var normalized = value;
    if (normalized.startsWith('/')) {
      normalized = normalized.substring(1);
    }
    if (normalized.endsWith('/')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    return normalized;
  }
}

class RouteMatch {
  RouteMatch(this.route, this.pathParams);
  final RouteSpec route;
  final Map<String, String> pathParams;
}
