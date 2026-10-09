import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'design_system/design_system.dart';
import 'providers/app_provider.dart';
import 'providers/classifier_state.dart';
import 'screens/home_screen.dart';
import 'screens/camera_screen.dart';
import 'screens/result_screen.dart';
import 'screens/ocr_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/history_screen.dart';
import 'screens/map_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/splash_screen.dart';

const _tabRoutes = ['/', '/history', '/dashboard', '/settings'];

final _router = GoRouter(
  initialLocation: '/splash',
  routes: [
    GoRoute(
      path: '/splash',
      builder: (_, __) => const SplashScreen(),
    ),
    ShellRoute(
      builder: (context, state, child) => _MainShell(child: child),
      routes: [
        GoRoute(path: '/', builder: (_, __) => const HomeScreen()),
        GoRoute(path: '/history', builder: (_, __) => const HistoryScreen()),
        GoRoute(path: '/dashboard', builder: (_, __) => const DashboardScreen()),
        GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen()),
      ],
    ),
    GoRoute(path: '/camera', builder: (_, __) => const CameraScreen()),
    GoRoute(path: '/result', builder: (_, __) => const ResultScreen()),
    GoRoute(path: '/ocr', builder: (_, __) => const OcrScreen()),
    GoRoute(path: '/map', builder: (_, __) => const MapScreen()),
  ],
);

class MaizeGuardApp extends ConsumerWidget {
  const MaizeGuardApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = ref.watch(isDarkModeProvider);
    return MaterialApp.router(
      title: 'MaizeGuard',
      theme: AgTechTheme.lightTheme,
      darkTheme: AgTechTheme.darkTheme,
      themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
      routerConfig: _router,
      debugShowCheckedModeBanner: false,
    );
  }
}

class _MainShell extends ConsumerWidget {
  const _MainShell({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final location = GoRouterState.of(context).uri.path;
    final tabIndex = _tabRoutes.indexOf(location).clamp(0, _tabRoutes.length - 1);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.canvasDark : AppColors.canvas,
      body: child,
      bottomNavigationBar: _TactileFloatingNav(tabIndex: tabIndex, isDark: isDark),
    );
  }
}

class _TactileFloatingNav extends StatelessWidget {
  final int tabIndex;
  final bool isDark;

  const _TactileFloatingNav({required this.tabIndex, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.transparent,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: SafeArea(
        top: false,
        child: Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: BoxDecoration(
            color: isDark ? AppColors.obsidianSurface : AppColors.paperSurface,
            borderRadius: BorderRadius.circular(32),
            border: Border.all(
              color: isDark ? AppColors.obsidianBorder : AppColors.paperBorder,
              width: 1.0,
            ),
            boxShadow: AppColors.dockShadow,
          ),
          child: Row(
            children: [
              _NavItem(
                icon: Icons.grass_outlined,
                activeIcon: Icons.grass_rounded,
                label: 'Field',
                route: '/',
                isSelected: tabIndex == 0,
              ),
              _NavItem(
                icon: Icons.history_rounded,
                activeIcon: Icons.manage_history_rounded,
                label: 'Records',
                route: '/history',
                isSelected: tabIndex == 1,
              ),
              // Prominent Tactile Scan Trigger
              const _CenterScanTrigger(),
              _NavItem(
                icon: Icons.analytics_outlined,
                activeIcon: Icons.analytics_rounded,
                label: 'Analytics',
                route: '/dashboard',
                isSelected: tabIndex == 2,
              ),
              _NavItem(
                icon: Icons.tune_outlined,
                activeIcon: Icons.tune_rounded,
                label: 'Settings',
                route: '/settings',
                isSelected: tabIndex == 3,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CenterScanTrigger extends ConsumerWidget {
  const _CenterScanTrigger();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final modelFailed = ref.watch(classifierStateProvider).isFailed;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: GestureDetector(
        onTap: modelFailed
            ? () => ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Disease model failed to load. Tap Retry on the Field tab.'),
                  ),
                )
            : () => context.push('/camera'),
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: AppColors.folderGreen,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: AppColors.folderGreen.withValues(alpha: 0.35),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: const Center(
            child: MaizeGuardLogo(
              size: 24,
              isDark: true,
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final String route;
  final bool isSelected;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.route,
    required this.isSelected,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeBg = isDark ? AppColors.obsidianSurfaceMuted : AppColors.folderGreenLight;
    final activeFg = isDark ? Colors.white : const Color(0xFF065F46);
    final inactiveFg = isDark ? AppColors.inkMutedDark : AppColors.inkMuted;

    return Expanded(
      child: InkWell(
        onTap: () => context.go(route),
        borderRadius: BorderRadius.circular(20),
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: EdgeInsets.symmetric(
              horizontal: isSelected ? 8 : 4,
              vertical: 4,
            ),
            decoration: BoxDecoration(
              color: isSelected ? activeBg : Colors.transparent,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isSelected ? activeIcon : icon,
                  color: isSelected ? activeFg : inactiveFg,
                  size: 20,
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: AppTypography.caption.copyWith(
                    fontSize: 9.5,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                    color: isSelected ? activeFg : inactiveFg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
