import 'dart:io';

class ScreenshotConfig {
  static final String? page = _normalize(
    Platform.environment['MOCKQUID_SCREENSHOT_PAGE'],
  );
  static final bool enabled = page != null;
  static final bool demoMode =
      Platform.environment['MOCKQUID_DEMO_MODE'] == '1';
  static final String? dialog = _normalizeDialog(
    Platform.environment['MOCKQUID_SCREENSHOT_DIALOG'],
  );
  static final String? scroll = _normalizeScroll(
    Platform.environment['MOCKQUID_SCREENSHOT_SCROLL'],
  );

  static String? _normalizeDialog(String? value) {
    if (value == null) return null;
    final normalized = value.trim().toLowerCase();
    if (normalized.isEmpty) return null;
    if (normalized == 'route_rules' || normalized == 'model_override') {
      return normalized;
    }
    return null;
  }

  static String? _normalizeScroll(String? value) {
    if (value == null) return null;
    final normalized = value.trim().toLowerCase();
    if (normalized.isEmpty) return null;
    if (normalized == 'routes_models') return normalized;
    return null;
  }

  static String? _normalize(String? value) {
    if (value == null) return null;
    final normalized = value.trim().toLowerCase();
    if (normalized.isEmpty) return null;
    if (normalized == 'dashboard' || normalized == 'home') return normalized;
    return null;
  }
}
