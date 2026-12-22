import 'package:flutter/widgets.dart';
import 'package:mockquid/l10n/app_localizations.dart';

extension L10nX on BuildContext {
  AppLocalizations get l10n =>
      AppLocalizations.of(this) ?? lookupAppLocalizations(const Locale('en'));
}
