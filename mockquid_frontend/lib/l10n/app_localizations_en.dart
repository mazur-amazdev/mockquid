// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Mockquid';

  @override
  String get dashboardTitle => 'Mockquid Projects';

  @override
  String get dashboardNewProject => 'New project';

  @override
  String get dashboardSearch => 'Search projects';

  @override
  String get dashboardSort => 'Sort';

  @override
  String get dashboardSortRecent => 'Recently added';

  @override
  String get dashboardSortName => 'Name';

  @override
  String get dashboardSortRunning => 'Running first';

  @override
  String get dashboardRunning => 'Running';

  @override
  String get dashboardStopped => 'Stopped';

  @override
  String get dashboardOpen => 'Open';

  @override
  String get dashboardStart => 'Start';

  @override
  String get dashboardStop => 'Stop';

  @override
  String get dashboardRename => 'Rename';

  @override
  String get dashboardDelete => 'Delete';

  @override
  String get dashboardCreateProject => 'New Project';

  @override
  String get dashboardProjectName => 'Project name';

  @override
  String get dashboardCancel => 'Cancel';

  @override
  String get dashboardCreate => 'Create';

  @override
  String get dashboardRenameProject => 'Rename Project';

  @override
  String get dashboardSave => 'Save';

  @override
  String get dashboardDeleteProject => 'Delete Project';

  @override
  String dashboardDeleteConfirm(Object name) {
    return 'Delete \"$name\"?';
  }

  @override
  String get dashboardAddProject => 'New Project';

  @override
  String get dashboardStartFailed => 'Start failed.';

  @override
  String get dashboardStopRelease => 'Stop and release';

  @override
  String get dashboardIgnore => 'Ignore';

  @override
  String get dashboardStaleTitle => 'Running server processes detected';

  @override
  String dashboardStaleBody(Object items) {
    return 'The following processes are still running:\\n\\n$items\\n\\nDo you want to stop them and free the ports?';
  }

  @override
  String dashboardStoppedSummary(Object killed) {
    return 'Stopped: $killed processes';
  }

  @override
  String dashboardStoppedWithRemaining(Object failed, Object killed) {
    return 'Stopped: $killed • Still running: $failed';
  }

  @override
  String dashboardPortLabel(Object port) {
    return 'Port: $port';
  }

  @override
  String get homeSave => 'Save';

  @override
  String get homeTagline => 'Mock APIs. Instantly.';

  @override
  String get homeSectionServer => 'Server';

  @override
  String get homeSectionSpec => 'OpenAPI Spec';

  @override
  String get homeSectionStatus => 'Status';

  @override
  String get homeSectionRoutes => 'Routes';

  @override
  String get homeSectionModels => 'Models';

  @override
  String get homePort => 'Port';

  @override
  String get homeStartServer => 'Start server';

  @override
  String get homeStopServer => 'Stop server';

  @override
  String get homeServerRunning => 'Running';

  @override
  String get homeServerStopped => 'Stopped';

  @override
  String get homeSpecFile => 'File';

  @override
  String get homeSpecRaw => 'Raw Text';

  @override
  String get homeSpecUrl => 'URL';

  @override
  String get homeSpecUrlLabel => 'Spec URL';

  @override
  String get homeSpecChooseFile => 'Choose file';

  @override
  String get homeSpecNoFile => 'No file selected';

  @override
  String get homeSpecOpenApiLabel => 'OpenAPI YAML/JSON';

  @override
  String get homeSpecLoad => 'Load spec';

  @override
  String get homeFetchRoutes => 'Fetch routes';

  @override
  String get homeFetchStatus => 'Fetch status';

  @override
  String homeBaseUrl(Object url) {
    return 'Base URL: $url';
  }

  @override
  String get homeLastState => 'Last state:';

  @override
  String get homeFilterRoutes => 'Filter (Method/Path/Key)';

  @override
  String get homeFilterModels => 'Filter (Model Name)';

  @override
  String get homeFilterOverridesOnly => 'Only with overrides';

  @override
  String get homeNoRoutes => 'No routes loaded yet.';

  @override
  String get homeNoModels => 'No models loaded yet.';

  @override
  String get homeNoMatches => 'No matches.';

  @override
  String get homeEditRules => 'Edit rules';

  @override
  String get homeSetDefaults => 'Set defaults';

  @override
  String get homeAddHeader => 'Add header';

  @override
  String get homeRequestHeaders => 'Request Headers';

  @override
  String get homeHeaderKey => 'Key';

  @override
  String get homeHeaderValue => 'Value';

  @override
  String get homeResponseSchemasMissing => 'No response schemas available.';

  @override
  String homeStatusLabel(Object code) {
    return 'Status $code';
  }

  @override
  String modelOverrideTitle(Object name) {
    return 'Model Override: $name';
  }

  @override
  String get modelOverrideCancel => 'Cancel';

  @override
  String get modelOverrideSave => 'Save';

  @override
  String get modelOverrideNoProps => 'No editable properties found.';

  @override
  String get modelOverrideAddItem => 'Add item';

  @override
  String modelOverrideItemLabel(Object index, Object type) {
    return 'Item $index ($type)';
  }

  @override
  String modelOverrideItemLabelFormat(
    Object format,
    Object index,
    Object type,
  ) {
    return 'Item $index ($type/$format)';
  }

  @override
  String ruleEditorTitle(Object routeKey) {
    return 'Rules: $routeKey';
  }

  @override
  String get ruleEditorDelay => 'fixedDelayMs (e.g. 300)';

  @override
  String get ruleEditorFailure => 'failureRate (0..1)';

  @override
  String get ruleEditorForceStatus => 'forceStatus (e.g. 500)';

  @override
  String get ruleEditorWeights => 'statusWeights JSON';

  @override
  String get ruleEditorFixedBody => 'fixedBody JSON';

  @override
  String get ruleEditorSeed => 'seedOverride (e.g. 123)';

  @override
  String get ruleEditorCancel => 'Cancel';

  @override
  String get ruleEditorSave => 'Save';
}
