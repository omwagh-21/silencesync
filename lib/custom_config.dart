import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// ============================================================================
/// QUITETIME CENTRAL CUSTOMIZATION FILE (`lib/custom_config.dart`)
/// ============================================================================
///
/// Centralized configuration for QuiteTime branding, colors, theme, typography,
/// spacing, corner radii, labels, localization, date/time formats, notification
/// templates, and optional UI visibility.
///
/// Edit values here and Hot Restart (`R`) to apply updates across the app.
/// ============================================================================
class CustomConfig {
  CustomConfig._();

  // ===========================================================================
  // 1. APP NAME & TAGLINE
  // ===========================================================================

  static const String appName = 'QuiteTime';
  static const String appTagline = 'Smart Sound Automation.';
  static const String appSubtitle = 'Automated Sound Profile & Schedule Control';
  static const String splashFooterText = 'Smart Sound Automation';

  // ===========================================================================
  // 2. PRIMARY, SECONDARY, SEMANTIC & SURFACE COLORS
  // ===========================================================================

  static const Color primaryColor = Color(0xFF2563EB);
  static const Color primaryDarkColor = Color(0xFF1D4ED8);
  static const Color darkPrimaryColor = Color(0xFF3B82F6);
  static const Color secondaryColor = Color(0xFF64748B);
  static const Color accentColor = Color(0xFF2563EB);
  static const Color darkAccentColor = Color(0xFF60A5FA);

  static const Color lightBackgroundColor = Color(0xFFF8FAFC);
  static const Color darkBackgroundColor = Color(0xFF0B1220);
  static const Color lightCardColor = Color(0xFFFFFFFF);
  static const Color darkCardColor = Color(0xFF151F30);

  // Sound mode & semantic status colors
  static const Color successColor = Color(0xFF16A34A); // Normal
  static const Color warningColor = Color(0xFFD97706); // Vibrate
  static const Color errorColor = Color(0xFFDC2626);   // Silent / DND / Alerts

  static const Color soundNormalColor = Color(0xFF16A34A);
  static const Color soundVibrateColor = Color(0xFFD97706);
  static const Color soundSilentColor = Color(0xFFDC2626);

  // ===========================================================================
  // 3. LIGHT / DARK THEME PREFERENCE
  // ===========================================================================

  static const ThemeMode defaultThemeMode = ThemeMode.system;

  // ===========================================================================
  // 4. FONT FAMILY & TEXT SIZES
  // ===========================================================================

  static const String fontFamily = 'Inter';
  static const List<String> fontFamilyFallback = ['sans-serif', 'Roboto', 'Arial'];

  static const double displayFontSize = 28.0;
  static const double headlineLargeFontSize = 26.0;
  static const double headingFontSize = 21.0;
  static const double sectionTitleFontSize = 19.0;
  static const double titleLargeFontSize = 17.5;
  static const double cardTitleFontSize = 15.5;
  static const double bodyFontSize = 14.5;
  static const double bodyMediumFontSize = 13.0;
  static const double captionFontSize = 12.0;
  static const double smallLabelFontSize = 11.0;
  static const double buttonFontSize = 14.5;

  // ===========================================================================
  // 5. CORNER RADII (Small: 10 dp, Medium: 16 dp, Large: 22 dp)
  // ===========================================================================

  static const double smallCornerRadius = 10.0;
  static const double buttonCornerRadius = 10.0;
  static const double inputCornerRadius = 10.0;
  static const double cardCornerRadius = 16.0;
  static const double largeCardCornerRadius = 22.0;
  static const double bottomSheetCornerRadius = 22.0;

  // ===========================================================================
  // 6. COMMON SPACING & SCREEN PADDING
  // ===========================================================================

  static const double spacingExtraSmall = 4.0;
  static const double spacingSmall = 8.0;
  static const double spacingMedium = 12.0;
  static const double spacingLarge = 16.0;
  static const double spacingExtraLarge = 20.0;
  static const double spacingSection = 24.0;

  static const double screenHorizontalPadding = 16.0;
  static const double screenVerticalPadding = 14.0;
  static const double cardInnerPadding = 16.0;

  // ===========================================================================
  // 7. SCREEN TITLES & COPY
  // ===========================================================================

  static const String welcomeMessage = 'Welcome to QuiteTime';
  static const String dashboardGreetingPrefix = 'Hello';
  static const String dashboardFallbackTitle = 'QuiteTime';
  static const String dashboardActiveRoutineTitle = 'Active Automation';
  static const String dashboardSoundStatusTitle = 'Sound Status';
  static const String dashboardTodaysRoutinesTitle = "Today's Routines";
  static const String dashboardTodaysRoutinesSubtitle = 'Scheduled for today';
  static const String dashboardRecentActivityTitle = 'Recent Activity';
  static const String dashboardNextAutomationTitle = 'Next Automation';

  static const String flipToSilenceTitle = 'Flip-to-Silence';
  static const String flipToSilenceSubtitle =
      'Turn your phone face down to silence it automatically.';

  static const String routinesScreenTitle = 'Routines';
  static const String routinesScreenSubtitle = 'Schedules & meetings';

  static const String placesScreenTitle = 'Places';
  static const String placesScreenSubtitle = 'GPS quiet zones & automatic silencing';

  static const String protectionScreenTitle = 'Protection';
  static const String protectionScreenSubtitle = 'VIP callers, repeat calls & call alerts';

  static const String activityHistoryTitle = 'Activity History';
  static const String profileSettingsTitle = 'Settings';

  // ===========================================================================
  // 8. FOUR-TAB BOTTOM NAVIGATION LABELS
  // ===========================================================================

  static const String navHomeLabel = 'Home';
  static const String navRoutinesLabel = 'Routines';
  static const String navPlacesLabel = 'Places';
  static const String navProtectionLabel = 'Protection';

  // ===========================================================================
  // 9. DEFAULT DATE & TIME FORMAT
  // ===========================================================================

  static const bool use24HourFormat = false;
  static const String dateFormatPattern = 'EEEE, d MMMM';
  static const String shortDateFormatPattern = 'EEE, MMM d';
  static const String fullDateFormatPattern = 'MMM d, y';

  // ===========================================================================
  // 10. DEFAULT LANGUAGE / LOCALE
  // ===========================================================================

  static const String defaultLanguageCode = 'en';
  static const String defaultCountryCode = '';

  static const Locale defaultLocale = defaultCountryCode == ''
      ? Locale(defaultLanguageCode)
      : Locale(defaultLanguageCode, defaultCountryCode);

  // ===========================================================================
  // 11. NOTIFICATION & ACTIVITY MESSAGE TEMPLATES
  // ===========================================================================

  static const String notifRoutineStartedTitle = 'Routine Started: {title}';
  static const String notifRoutineStartedBody =
      'Active quiet window started. Phone silenced.';

  static const String notifRoutineCompletedTitle = 'Routine Completed';
  static const String notifRoutineCompletedBody =
      'Scheduled quiet time ended. Phone ringer restored.';

  static const String notifSoundRestoredTitle = 'Sound Restored';
  static const String notifSoundRestoredBody =
      'Phone ringer volume and notifications set to Normal.';

  static const String notifSoundModeChangedTitle = 'Phone switched to {mode}';
  static const String notifSoundModeChangedBody =
      'Device ringer set to {mode} mode.';

  static const String notifMeetingStartedTitle = 'Meeting Active: {title}';
  static const String notifMeetingStartedBody =
      'Phone switched to {mode} for your meeting.';

  static const String notifMeetingEndedTitle = 'Meeting Ended';
  static const String notifMeetingEndedBody =
      'Meeting finished. Checking remaining rules.';

  static const String notifLocationEnteredTitle = 'Place Entered: {name}';
  static const String notifLocationEnteredBody =
      'Entered {name} ({distance}m away). Mode set to {mode}.';

  static const String notifLocationExitedTitle = 'Left {name}';
  static const String notifLocationExitedBody =
      'Moved {distance}m away from {name}.';

  static const String notifVipBypassTitle = 'VIP Call Bypass: {name}';
  static const String notifVipBypassBody =
      'VIP caller allowed to ring through ({behavior}).';

  static const String notifRepeatCallTitle = 'Repeat Call Override ({count} calls)';
  static const String notifRepeatCallBody =
      'Same number called {count} times in {minutes} min. Emergency ringer activated.';

  static const String scheduleSavedMessage =
      'Routine "{title}" saved successfully.';

  // ===========================================================================
  // 12. FEATURE VISIBILITY FLAGS
  // ===========================================================================

  static const bool showDashboardWelcomeBanner = false;
  static const bool showBackgroundSetupBanner = true;
  static const bool showGuestModeBanner = true;
  static const bool showManualSoundControls = true;
  static const bool showFlipToSilenceCard = true;
  static const bool showNextAutomationCard = true;
  static const bool showTodaysRoutinesSection = true;
  static const bool showRecentActivitySection = true;
  static const bool showThemeSelectorSection = true;
  static const bool showManualHardwareTestSection = true;
  static const bool showAppGuideActions = true;
  static const bool showAppFooter = true;

  // ===========================================================================
  // INTERNAL FORMATTING HELPERS
  // ===========================================================================

  static String formatTime(int hour, int minute) {
    final m = minute.toString().padLeft(2, '0');
    if (use24HourFormat) {
      final h = hour.toString().padLeft(2, '0');
      return '$h:$m';
    }
    final period = hour >= 12 ? 'PM' : 'AM';
    final standardHour = hour % 12 == 0 ? 12 : hour % 12;
    return '$standardHour:$m $period';
  }

  static String formatTimeOfDay(TimeOfDay time) =>
      formatTime(time.hour, time.minute);

  static String formatTimeRange(
    int startHour,
    int startMinute,
    int endHour,
    int endMinute,
  ) {
    return '${formatTime(startHour, startMinute)} – ${formatTime(endHour, endMinute)}';
  }

  static String formatDate(DateTime date, {String? pattern}) {
    final effectivePattern = pattern ?? dateFormatPattern;
    if (defaultLanguageCode == 'en' && defaultCountryCode.isEmpty) {
      return DateFormat(effectivePattern).format(date);
    }
    final localeTag = defaultCountryCode.isEmpty
        ? defaultLanguageCode
        : '${defaultLanguageCode}_$defaultCountryCode';
    try {
      return DateFormat(effectivePattern, localeTag).format(date);
    } catch (_) {
      return DateFormat(effectivePattern).format(date);
    }
  }

  static String formatMessage(String template, Map<String, String> values) {
    var result = template;
    values.forEach((key, value) {
      result = result.replaceAll('{$key}', value);
    });
    return result;
  }

  static String timeOfDayGreeting([DateTime? now]) {
    final hour = (now ?? DateTime.now()).hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }
}
