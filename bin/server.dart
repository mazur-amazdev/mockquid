import 'dart:io';
import 'package:shelf/shelf_io.dart';
import 'package:shelf/shelf.dart';
import 'package:mockquid_server/mockquid_server.dart';

void main(List<String> args) async {
  final env = Platform.environment;
  final host = resolveBindHost(env);
  final port = int.parse(env['PORT'] ?? '8080');

  final controller = MockServerController(
    specRepository: OpenApiSpecRepository(),
    rules: RuleRepositoryInMemory(),
    generator: DataGenerator(),
    logger: Logger(),
  );

  final handler = Pipeline()
      .addMiddleware(logRequests())
      .addMiddleware(jsonContentType())
      .addHandler(
        buildRouter(controller, loopbackOnly: isLoopbackHost(host)).call,
      );

  final server = await serve(handler, host, port);
  final address = server.address.address;
  controller.logger.info('Server listening on $address:${server.port}');
  if (!isLoopbackHost(host)) {
    controller.logger.info(
      'WARNING: bound to $address. The admin API has no authentication and '
      'is reachable from the network.',
    );
  }
}
