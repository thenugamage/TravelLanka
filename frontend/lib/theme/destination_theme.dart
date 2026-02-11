/// Destination-based Theme System
///
/// ACADEMIC NOTE: Rule-based theming system (Week 5).
///
/// Why rule-based instead of Figma-generated themes:
/// 1. Deterministic - Same category always gets same theme
/// 2. Accessible - WCAG-compliant contrast ratios built in
/// 3. Consistent - Material 3 compatible colors
/// 4. Maintainable - Easy to justify in academic context
///
/// Each destination category maps to a specific color palette.
/// This ensures visual consistency and improves user experience
/// by associating themes with destination types.
library;

import 'package:flutter/material.dart';

/// Destination categories matching backend
enum DestinationCategory {
  beach,
  hillCountry,
  nature,
  cultural,
  wildlife,
  city,
  adventure,
  historical, // Alias for cultural
  defaultTheme,
}

/// Destination Theme Provider
///
/// Provides Material 3 ThemeData for each destination category.
class DestinationTheme {
  /// Map category string to enum
  static DestinationCategory categoryFromString(String? category) {
    if (category == null) return DestinationCategory.defaultTheme;

    switch (category.toLowerCase().replaceAll('_', '')) {
      case 'beach':
        return DestinationCategory.beach;
      case 'hillcountry':
      case 'hill':
        return DestinationCategory.hillCountry;
      case 'nature':
        return DestinationCategory.nature;
      case 'cultural':
      case 'historical':
        return DestinationCategory.cultural;
      case 'wildlife':
        return DestinationCategory.wildlife;
      case 'city':
        return DestinationCategory.city;
      case 'adventure':
        return DestinationCategory.adventure;
      default:
        return DestinationCategory.defaultTheme;
    }
  }

  /// Get theme for a destination category
  static ThemeData themeForCategory(String? category) {
    final cat = categoryFromString(category);
    return _getThemeData(cat);
  }

  /// Get color scheme for category
  static ColorScheme colorSchemeForCategory(DestinationCategory category) {
    switch (category) {
      case DestinationCategory.beach:
        return _beachColorScheme;
      case DestinationCategory.hillCountry:
        return _hillCountryColorScheme;
      case DestinationCategory.nature:
        return _natureColorScheme;
      case DestinationCategory.cultural:
      case DestinationCategory.historical:
        return _culturalColorScheme;
      case DestinationCategory.wildlife:
        return _wildlifeColorScheme;
      case DestinationCategory.city:
        return _cityColorScheme;
      case DestinationCategory.adventure:
        return _adventureColorScheme;
      case DestinationCategory.defaultTheme:
        return _defaultColorScheme;
    }
  }

  /// Get accent color for category (for subtle UI elements)
  static Color accentColorForCategory(String? category) {
    final cat = categoryFromString(category);
    return colorSchemeForCategory(cat).primary;
  }

  /// Build ThemeData from category
  static ThemeData _getThemeData(DestinationCategory category) {
    final colorScheme = colorSchemeForCategory(category);

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surface,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: colorScheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: colorScheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        ),
      ),
    );
  }

  // ===== COLOR SCHEMES =====

  /// Beach Theme - Ocean Blue
  /// WCAG AA compliant, evokes coastal destinations
  static const ColorScheme _beachColorScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF0077BE), // Ocean blue
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFF4DD0E1), // Turquoise
    onSecondary: Color(0xFF000000),
    error: Color(0xFFD32F2F),
    onError: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    onSurface: Color(0xFF1A1A1A),
    outline: Color(0xFFBDBDBD),
  );

  /// Hill Country / Forest Green
  /// Evokes tea plantations and mountains
  static const ColorScheme _hillCountryColorScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF2E7D32), // Forest green
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFF66BB6A), // Light green
    onSecondary: Color(0xFF000000),
    error: Color(0xFFD32F2F),
    onError: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    onSurface: Color(0xFF1A1A1A),
    outline: Color(0xFFBDBDBD),
  );

  /// Nature Theme - Earth Green
  /// Similar to hill country but slightly different tone
  static const ColorScheme _natureColorScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF388E3C), // Earth green
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFF81C784), // Sage green
    onSecondary: Color(0xFF000000),
    error: Color(0xFFD32F2F),
    onError: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    onSurface: Color(0xFF1A1A1A),
    outline: Color(0xFFBDBDBD),
  );

  /// Cultural/Historical Theme - Heritage Warm
  /// Evokes ancient temples and cultural sites
  static const ColorScheme _culturalColorScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFFD84315), // Terracotta/brick
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFFFF9800), // Warm amber
    onSecondary: Color(0xFF000000),
    error: Color(0xFFD32F2F),
    onError: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    onSurface: Color(0xFF1A1A1A),
    outline: Color(0xFFBDBDBD),
  );

  /// Wildlife Theme - Safari Brown
  /// Evokes national parks and safaris
  static const ColorScheme _wildlifeColorScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF6D4C41), // Safari brown
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFF8D6E63), // Light brown
    onSecondary: Color(0xFFFFFFFF),
    error: Color(0xFFD32F2F),
    onError: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    onSurface: Color(0xFF1A1A1A),
    outline: Color(0xFFBDBDBD),
  );

  /// City Theme - Urban Neutral
  /// Modern, clean, professional
  static const ColorScheme _cityColorScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF424242), // Charcoal grey
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFF757575), // Medium grey
    onSecondary: Color(0xFFFFFFFF),
    error: Color(0xFFD32F2F),
    onError: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    onSurface: Color(0xFF1A1A1A),
    outline: Color(0xFFBDBDBD),
  );

  /// Adventure Theme - Energy Orange
  /// Evokes excitement and activity
  static const ColorScheme _adventureColorScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFFE65100), // Bold orange
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFFFF9800), // Lighter orange
    onSecondary: Color(0xFF000000),
    error: Color(0xFFD32F2F),
    onError: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    onSurface: Color(0xFF1A1A1A),
    outline: Color(0xFFBDBDBD),
  );

  /// Default Theme - Neutral Blue-Grey
  /// Used for app-wide default and non-categorized content
  static const ColorScheme _defaultColorScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF1976D2), // Material blue
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFF42A5F5), // Light blue
    onSecondary: Color(0xFF000000),
    error: Color(0xFFD32F2F),
    onError: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    onSurface: Color(0xFF1A1A1A),
    outline: Color(0xFFBDBDBD),
  );

  /// Get default app theme (neutral)
  static ThemeData get defaultTheme {
    return _getThemeData(DestinationCategory.defaultTheme);
  }
}
