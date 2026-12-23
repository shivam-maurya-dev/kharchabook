import 'package:flutter/material.dart';
import 'core/app_theme.dart';
import 'data/settings_service.dart';
import 'presentation/screens/history_screen.dart';
import 'presentation/screens/home_screen.dart';
import 'presentation/screens/onboarding_screen.dart';
import 'presentation/screens/pin_screen.dart';
import 'presentation/screens/reports_screen.dart';
import 'presentation/screens/settings_screen.dart';
import 'presentation/state/app_state.dart';

void main() => runApp(const KharchaBookApp());

class KharchaBookApp extends StatefulWidget {
  const KharchaBookApp({super.key});
  @override
  State<KharchaBookApp> createState() => _KharchaBookAppState();
}

class _KharchaBookAppState extends State<KharchaBookApp> {
  final _state = AppState();
  bool? _onboardingDone;
  bool _unlocked = false;
  bool _pinRequired = false;

  @override
  void initState() {
    super.initState();
    _state.addListener(() => setState(() {}));
    _init();
  }

  Future<void> _init() async {
    await _state.load();
    _onboardingDone = await SettingsService.onboardingDone();
    _pinRequired = (await SettingsService.pin()) != null;
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'KharchaBook',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: _state.darkMode ? ThemeMode.dark : ThemeMode.light,
      home: _home(),
    );
  }

  Widget _home() {
    if (_onboardingDone == null || _state.loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!_onboardingDone!) {
      return OnboardingScreen(
          onDone: () => setState(() => _onboardingDone = true));
    }
    if (_pinRequired && !_unlocked) {
      return PinScreen(onUnlocked: () => setState(() => _unlocked = true));
    }
    return MainShell(state: _state);
  }
}

class MainShell extends StatefulWidget {
  final AppState state;
  const MainShell({super.key, required this.state});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(
          state: widget.state, onSeeAll: () => setState(() => _index = 1)),
      HistoryScreen(state: widget.state),
      ReportsScreen(state: widget.state),
      SettingsScreen(state: widget.state),
    ];
    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.list), label: 'History'),
          NavigationDestination(icon: Icon(Icons.pie_chart), label: 'Reports'),
          NavigationDestination(icon: Icon(Icons.settings), label: 'Settings'),
        ],
      ),
    );
  }
}
