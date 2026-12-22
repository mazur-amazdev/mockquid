import '../domain/models.dart';

abstract class RuleRepository {
  MockRuleSet? getGlobal();
  MockRuleSet? getRoute(String routeKey);
  Map<String, dynamic>? getModelOverride(String modelName);
  void setGlobal(MockRuleSet rules);
  void setRoute(String routeKey, MockRuleSet rules);
  void setModelOverride(String modelName, Map<String, dynamic> overrideValue);
}

class RuleRepositoryInMemory implements RuleRepository {
  MockRuleSet? _global;
  final Map<String, MockRuleSet> _routes = {};
  final Map<String, Map<String, dynamic>> _modelOverrides = {};

  @override
  MockRuleSet? getGlobal() => _global;

  @override
  MockRuleSet? getRoute(String routeKey) => _routes[routeKey];

  @override
  Map<String, dynamic>? getModelOverride(String modelName) =>
      _modelOverrides[modelName];

  @override
  void setGlobal(MockRuleSet rules) {
    _global = rules;
  }

  @override
  void setRoute(String routeKey, MockRuleSet rules) {
    _routes[routeKey] = rules;
  }

  @override
  void setModelOverride(String modelName, Map<String, dynamic> overrideValue) {
    _modelOverrides[modelName] = overrideValue;
  }
}
