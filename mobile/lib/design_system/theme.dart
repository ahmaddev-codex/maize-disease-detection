import 'package:flutter/material.dart';
import 'field_ui.dart';

/// Material defaults for the parts the screens do not draw themselves: date
/// picker, snack bars, text cursor and the licence page.
abstract class AppTheme {
  static final ThemeData lightTheme = _theme(Brightness.light, UiColors.light);
  static final ThemeData darkTheme = _theme(Brightness.dark, UiColors.dark);

  static ThemeData _theme(Brightness brightness, UiColors c) => ThemeData(
        brightness: brightness,
        fontFamily: 'Geist',
        scaffoldBackgroundColor: c.canvas,
        colorScheme: ColorScheme.fromSeed(
          seedColor: UiColors.brand,
          brightness: brightness,
          primary: c.action,
          onPrimary: c.onAction,
          surface: c.canvas,
          onSurface: c.text,
          onSurfaceVariant: c.textSecondary,
          surfaceContainerHigh: c.soft,
          outline: c.border,
          error: c.sickText,
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: c.canvas,
          foregroundColor: c.text,
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
        switchTheme: SwitchThemeData(
          trackColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected) ? c.action : c.canvas,
          ),
          thumbColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected) ? c.onAction : c.textSecondary,
          ),
          trackOutlineColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected) ? c.action : c.textSecondary,
          ),
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: c.nav,
          contentTextStyle: UiText.label.copyWith(color: Colors.white),
        ),
      );
}
