import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import '../application/controller.dart';
import 'http.dart';

const adminPrefix = '/__admin';

/// Builds the top-level router. Set [loopbackOnly] to `false` when the server
/// is intentionally reachable under other host names (e.g. `HOST=0.0.0.0`).
Router buildRouter(
  MockServerController controller, {
  bool loopbackOnly = true,
}) {
  final router = Router();
  final adminHandler = const Pipeline()
      .addMiddleware(rejectForeignRequests(loopbackOnly: loopbackOnly))
      .addMiddleware(badRequestOnFormatError())
      .addHandler(buildAdminRouter(controller).call);
  router.mount(adminPrefix, adminHandler);
  router.all('/<path|.*>', controller.handleRequest);
  return router;
}

Router buildAdminRouter(MockServerController controller) {
  final router = Router();
  router.post('/spec', controller.loadSpecHandler);
  router.post('/config', controller.loadConfigHandler);
  router.post('/server/start', controller.startHandler);
  router.post('/server/stop', controller.stopHandler);
  router.post('/server/reload', controller.reloadHandler);
  router.get('/routes', controller.routesHandler);
  router.get('/models', controller.modelsHandler);
  router.put(
    '/models/<modelName>/override',
    controller.setModelOverrideHandler,
  );
  router.put('/rules/global', controller.setGlobalRulesHandler);
  router.put('/rules/route/<routeKey>', controller.setRouteRulesHandler);
  router.get('/state', controller.stateHandler);
  router.get('/openapi.json', controller.openApiHandler);
  router.get('/openapi.admin.json', controller.openApiAdminHandler);
  router.get('/openapi.spec.json', controller.openApiSpecHandler);
  router.get('/openapi.yaml', controller.openApiYamlHandler);
  router.get('/openapi.admin.yaml', controller.openApiAdminYamlHandler);
  router.get('/openapi.spec.yaml', controller.openApiSpecYamlHandler);
  router.get('/docs', controller.docsHandler);
  router.get('/docs/combined', controller.docsCombinedHandler);
  router.get('/docs/admin', controller.docsAdminHandler);
  router.get('/docs/spec', controller.docsSpecHandler);
  return router;
}
