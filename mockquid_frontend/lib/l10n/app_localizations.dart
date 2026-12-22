import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Mockquid'**
  String get appTitle;

  /// No description provided for @dashboardTitle.
  ///
  /// In en, this message translates to:
  /// **'Mockquid Projects'**
  String get dashboardTitle;

  /// No description provided for @dashboardNewProject.
  ///
  /// In en, this message translates to:
  /// **'New project'**
  String get dashboardNewProject;

  /// No description provided for @dashboardSearch.
  ///
  /// In en, this message translates to:
  /// **'Search projects'**
  String get dashboardSearch;

  /// No description provided for @dashboardSort.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get dashboardSort;

  /// No description provided for @dashboardSortRecent.
  ///
  /// In en, this message translates to:
  /// **'Recently added'**
  String get dashboardSortRecent;

  /// No description provided for @dashboardSortName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get dashboardSortName;

  /// No description provided for @dashboardSortRunning.
  ///
  /// In en, this message translates to:
  /// **'Running first'**
  String get dashboardSortRunning;

  /// No description provided for @dashboardRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get dashboardRunning;

  /// No description provided for @dashboardStopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped'**
  String get dashboardStopped;

  /// No description provided for @dashboardOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get dashboardOpen;

  /// No description provided for @dashboardStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get dashboardStart;

  /// No description provided for @dashboardStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get dashboardStop;

  /// No description provided for @dashboardRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get dashboardRename;

  /// No description provided for @dashboardDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get dashboardDelete;

  /// No description provided for @dashboardCreateProject.
  ///
  /// In en, this message translates to:
  /// **'New Project'**
  String get dashboardCreateProject;

  /// No description provided for @dashboardProjectName.
  ///
  /// In en, this message translates to:
  /// **'Project name'**
  String get dashboardProjectName;

  /// No description provided for @dashboardCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get dashboardCancel;

  /// No description provided for @dashboardCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get dashboardCreate;

  /// No description provided for @dashboardRenameProject.
  ///
  /// In en, this message translates to:
  /// **'Rename Project'**
  String get dashboardRenameProject;

  /// No description provided for @dashboardSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get dashboardSave;

  /// No description provided for @dashboardDeleteProject.
  ///
  /// In en, this message translates to:
  /// **'Delete Project'**
  String get dashboardDeleteProject;

  /// No description provided for @dashboardDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"?'**
  String dashboardDeleteConfirm(Object name);

  /// No description provided for @dashboardAddProject.
  ///
  /// In en, this message translates to:
  /// **'New Project'**
  String get dashboardAddProject;

  /// No description provided for @dashboardStartFailed.
  ///
  /// In en, this message translates to:
  /// **'Start failed.'**
  String get dashboardStartFailed;

  /// No description provided for @dashboardStopRelease.
  ///
  /// In en, this message translates to:
  /// **'Stop and release'**
  String get dashboardStopRelease;

  /// No description provided for @dashboardIgnore.
  ///
  /// In en, this message translates to:
  /// **'Ignore'**
  String get dashboardIgnore;

  /// No description provided for @dashboardStaleTitle.
  ///
  /// In en, this message translates to:
  /// **'Running server processes detected'**
  String get dashboardStaleTitle;

  /// No description provided for @dashboardStaleBody.
  ///
  /// In en, this message translates to:
  /// **'The following processes are still running:\\n\\n{items}\\n\\nDo you want to stop them and free the ports?'**
  String dashboardStaleBody(Object items);

  /// No description provided for @dashboardStoppedSummary.
  ///
  /// In en, this message translates to:
  /// **'Stopped: {killed} processes'**
  String dashboardStoppedSummary(Object killed);

  /// No description provided for @dashboardStoppedWithRemaining.
  ///
  /// In en, this message translates to:
  /// **'Stopped: {killed} • Still running: {failed}'**
  String dashboardStoppedWithRemaining(Object failed, Object killed);

  /// No description provided for @dashboardPortLabel.
  ///
  /// In en, this message translates to:
  /// **'Port: {port}'**
  String dashboardPortLabel(Object port);

  /// No description provided for @homeSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get homeSave;

  /// No description provided for @homeTagline.
  ///
  /// In en, this message translates to:
  /// **'Mock APIs. Instantly.'**
  String get homeTagline;

  /// No description provided for @homeSectionServer.
  ///
  /// In en, this message translates to:
  /// **'Server'**
  String get homeSectionServer;

  /// No description provided for @homeSectionSpec.
  ///
  /// In en, this message translates to:
  /// **'OpenAPI Spec'**
  String get homeSectionSpec;

  /// No description provided for @homeSectionStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get homeSectionStatus;

  /// No description provided for @homeSectionRoutes.
  ///
  /// In en, this message translates to:
  /// **'Routes'**
  String get homeSectionRoutes;

  /// No description provided for @homeSectionModels.
  ///
  /// In en, this message translates to:
  /// **'Models'**
  String get homeSectionModels;

  /// No description provided for @homePort.
  ///
  /// In en, this message translates to:
  /// **'Port'**
  String get homePort;

  /// No description provided for @homeStartServer.
  ///
  /// In en, this message translates to:
  /// **'Start server'**
  String get homeStartServer;

  /// No description provided for @homeStopServer.
  ///
  /// In en, this message translates to:
  /// **'Stop server'**
  String get homeStopServer;

  /// No description provided for @homeServerRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get homeServerRunning;

  /// No description provided for @homeServerStopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped'**
  String get homeServerStopped;

  /// No description provided for @homeSpecFile.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get homeSpecFile;

  /// No description provided for @homeSpecRaw.
  ///
  /// In en, this message translates to:
  /// **'Raw Text'**
  String get homeSpecRaw;

  /// No description provided for @homeSpecUrl.
  ///
  /// In en, this message translates to:
  /// **'URL'**
  String get homeSpecUrl;

  /// No description provided for @homeSpecUrlLabel.
  ///
  /// In en, this message translates to:
  /// **'Spec URL'**
  String get homeSpecUrlLabel;

  /// No description provided for @homeSpecChooseFile.
  ///
  /// In en, this message translates to:
  /// **'Choose file'**
  String get homeSpecChooseFile;

  /// No description provided for @homeSpecNoFile.
  ///
  /// In en, this message translates to:
  /// **'No file selected'**
  String get homeSpecNoFile;

  /// No description provided for @homeSpecOpenApiLabel.
  ///
  /// In en, this message translates to:
  /// **'OpenAPI YAML/JSON'**
  String get homeSpecOpenApiLabel;

  /// No description provided for @homeSpecLoad.
  ///
  /// In en, this message translates to:
  /// **'Load spec'**
  String get homeSpecLoad;

  /// No description provided for @homeFetchRoutes.
  ///
  /// In en, this message translates to:
  /// **'Fetch routes'**
  String get homeFetchRoutes;

  /// No description provided for @homeFetchStatus.
  ///
  /// In en, this message translates to:
  /// **'Fetch status'**
  String get homeFetchStatus;

  /// No description provided for @homeBaseUrl.
  ///
  /// In en, this message translates to:
  /// **'Base URL: {url}'**
  String homeBaseUrl(Object url);

  /// No description provided for @homeLastState.
  ///
  /// In en, this message translates to:
  /// **'Last state:'**
  String get homeLastState;

  /// No description provided for @homeFilterRoutes.
  ///
  /// In en, this message translates to:
  /// **'Filter (Method/Path/Key)'**
  String get homeFilterRoutes;

  /// No description provided for @homeFilterModels.
  ///
  /// In en, this message translates to:
  /// **'Filter (Model Name)'**
  String get homeFilterModels;

  /// No description provided for @homeFilterOverridesOnly.
  ///
  /// In en, this message translates to:
  /// **'Only with overrides'**
  String get homeFilterOverridesOnly;

  /// No description provided for @homeNoRoutes.
  ///
  /// In en, this message translates to:
  /// **'No routes loaded yet.'**
  String get homeNoRoutes;

  /// No description provided for @homeNoModels.
  ///
  /// In en, this message translates to:
  /// **'No models loaded yet.'**
  String get homeNoModels;

  /// No description provided for @homeNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No matches.'**
  String get homeNoMatches;

  /// No description provided for @homeEditRules.
  ///
  /// In en, this message translates to:
  /// **'Edit rules'**
  String get homeEditRules;

  /// No description provided for @homeSetDefaults.
  ///
  /// In en, this message translates to:
  /// **'Set defaults'**
  String get homeSetDefaults;

  /// No description provided for @homeAddHeader.
  ///
  /// In en, this message translates to:
  /// **'Add header'**
  String get homeAddHeader;

  /// No description provided for @homeRequestHeaders.
  ///
  /// In en, this message translates to:
  /// **'Request Headers'**
  String get homeRequestHeaders;

  /// No description provided for @homeHeaderKey.
  ///
  /// In en, this message translates to:
  /// **'Key'**
  String get homeHeaderKey;

  /// No description provided for @homeHeaderValue.
  ///
  /// In en, this message translates to:
  /// **'Value'**
  String get homeHeaderValue;

  /// No description provided for @homeResponseSchemasMissing.
  ///
  /// In en, this message translates to:
  /// **'No response schemas available.'**
  String get homeResponseSchemasMissing;

  /// No description provided for @homeStatusLabel.
  ///
  /// In en, this message translates to:
  /// **'Status {code}'**
  String homeStatusLabel(Object code);

  /// No description provided for @modelOverrideTitle.
  ///
  /// In en, this message translates to:
  /// **'Model Override: {name}'**
  String modelOverrideTitle(Object name);

  /// No description provided for @modelOverrideCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get modelOverrideCancel;

  /// No description provided for @modelOverrideSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get modelOverrideSave;

  /// No description provided for @modelOverrideNoProps.
  ///
  /// In en, this message translates to:
  /// **'No editable properties found.'**
  String get modelOverrideNoProps;

  /// No description provided for @modelOverrideAddItem.
  ///
  /// In en, this message translates to:
  /// **'Add item'**
  String get modelOverrideAddItem;

  /// No description provided for @modelOverrideItemLabel.
  ///
  /// In en, this message translates to:
  /// **'Item {index} ({type})'**
  String modelOverrideItemLabel(Object index, Object type);

  /// No description provided for @modelOverrideItemLabelFormat.
  ///
  /// In en, this message translates to:
  /// **'Item {index} ({type}/{format})'**
  String modelOverrideItemLabelFormat(Object format, Object index, Object type);

  /// No description provided for @ruleEditorTitle.
  ///
  /// In en, this message translates to:
  /// **'Rules: {routeKey}'**
  String ruleEditorTitle(Object routeKey);

  /// No description provided for @ruleEditorDelay.
  ///
  /// In en, this message translates to:
  /// **'fixedDelayMs (e.g. 300)'**
  String get ruleEditorDelay;

  /// No description provided for @ruleEditorFailure.
  ///
  /// In en, this message translates to:
  /// **'failureRate (0..1)'**
  String get ruleEditorFailure;

  /// No description provided for @ruleEditorForceStatus.
  ///
  /// In en, this message translates to:
  /// **'forceStatus (e.g. 500)'**
  String get ruleEditorForceStatus;

  /// No description provided for @ruleEditorWeights.
  ///
  /// In en, this message translates to:
  /// **'statusWeights JSON'**
  String get ruleEditorWeights;

  /// No description provided for @ruleEditorFixedBody.
  ///
  /// In en, this message translates to:
  /// **'fixedBody JSON'**
  String get ruleEditorFixedBody;

  /// No description provided for @ruleEditorSeed.
  ///
  /// In en, this message translates to:
  /// **'seedOverride (e.g. 123)'**
  String get ruleEditorSeed;

  /// No description provided for @ruleEditorCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get ruleEditorCancel;

  /// No description provided for @ruleEditorSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get ruleEditorSave;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
