import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'design_system/design_system.dart';
import 'providers/app_provider.dart';
import 'navigation/open_scan.dart';
import 'screens/home_screen.dart';
import 'screens/analytics_screen.dart';
import 'screens/camera_screen.dart';
import 'screens/compare_screen.dart';
import 'screens/result_screen.dart';
import 'screens/ocr_screen.dart';
import 'screens/history_screen.dart';
import 'screens/language_sheet.dart';
import 'screens/settings_screen.dart';
import 'screens/splash_screen.dart';

const _tabRoutes = ['/', '/history', '/analytics', '/settings'];

final _router = GoRouter(
  initialLocation: '/splash',
  routes: [
    GoRoute(
      path: '/splash',
      builder: (_, __) => const SplashScreen(),
    ),
    GoRoute(path: '/language', builder: (_, __) => const LanguageScreen()),
    ShellRoute(
      builder: (context, state, child) => _MainShell(child: child),
      routes: [
        GoRoute(path: '/', builder: (_, __) => const HomeScreen()),
        GoRoute(path: '/history', builder: (_, __) => const HistoryScreen()),
        GoRoute(path: '/analytics', builder: (_, __) => const AnalyticsScreen()),
        GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen()),
      ],
    ),
    GoRoute(
        path: '/camera',
        builder: (_, state) => CameraScreen(openGallery: state.extra == kOpenGallery)),
    GoRoute(path: '/result', builder: (_, __) => const ResultScreen()),
    GoRoute(path: '/compare', builder: (_, __) => const CompareScreen()),
    GoRoute(path: '/ocr', builder: (_, __) => const OcrScreen()),
  ],
);

class MaizeGuardApp extends ConsumerWidget {
  const MaizeGuardApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = ref.watch(isDarkModeProvider);
    return MaterialApp.router(
      title: 'MaizeGuard',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
      routerConfig: _router,
      debugShowCheckedModeBanner: false,
      // Dark status-bar icons on light screens; a screen can still set its own.
      builder: (_, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        child: child!,
      ),
    );
  }
}

class _MainShell extends StatelessWidget {
  const _MainShell({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).uri.path;
    final tabIndex = _tabRoutes.indexOf(location).clamp(0, _tabRoutes.length - 1);

    return Scaffold(
      backgroundColor: UiColors.of(context).canvas,
      body: child,
      bottomNavigationBar: _NavPill(tabIndex: tabIndex),
    );
  }
}

class _NavPill extends StatelessWidget {
  const _NavPill({required this.tabIndex});
  final int tabIndex;

  static const _tabs = [
    ('home-2', 'Home'),
    ('leaf', 'My field'),
    ('chart-square', 'Analytics'),
    ('settings', 'Settings'),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Material(
          color: UiColors.of(context).nav,
          shape: const StadiumBorder(),
          child: SizedBox(
            height: 74,
            child: Padding(
              padding: const EdgeInsets.all(7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, tab) in _tabs.indexed)
                    Expanded(child: _tab(context, i, tab.$1, tab.$2)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tab(BuildContext context, int i, String icon, String label) {
    final selected = i == tabIndex;
    final fg = selected ? UiColors.ink : Colors.white;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? UiColors.brand : Colors.transparent,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.go(_tabRoutes[i]),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            // Shrinks rather than overflowing when the phone's text is large.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SolarIcon('$icon-${selected ? 'bold' : 'linear'}', color: fg),
                  const SizedBox(height: 3),
                  Text(label, style: UiText.tab.copyWith(color: fg)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
