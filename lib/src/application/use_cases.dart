import '../domain/models.dart';
import '../domain/route_table.dart';

class BuildRouteTableUseCase {
  RouteTable execute(OpenApiSpec spec) {
    return RouteTable(spec.routes);
  }
}
