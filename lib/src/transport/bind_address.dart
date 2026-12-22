import 'dart:io';

/// Resolves the address the server binds to from the `HOST` environment
/// variable.
///
/// Defaults to the IPv4 loopback address: the admin API has no
/// authentication and can read local files and fetch URLs, so it must not be
/// reachable from the network unless explicitly requested (e.g. `HOST=0.0.0.0`
/// inside a container).
///
/// Returns an [InternetAddress] for IP literals and `localhost`, otherwise the
/// host name as a [String] (both are accepted by `shelf_io.serve`).
Object resolveBindHost(Map<String, String> environment) {
  final raw = environment['HOST']?.trim() ?? '';
  if (raw.isEmpty || raw == 'localhost') {
    return InternetAddress.loopbackIPv4;
  }
  return InternetAddress.tryParse(raw) ?? raw;
}

/// Whether [host] (as returned by [resolveBindHost]) only accepts local
/// connections.
bool isLoopbackHost(Object host) => host is InternetAddress && host.isLoopback;
