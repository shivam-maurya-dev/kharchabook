import 'package:flutter/material.dart';
import 'core/app_theme.dart';
import 'data/platform_services.dart';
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

class _KharchaBookAppState extends State<KharchaBookApp>
    with WidgetsBindingObserver {
  final _state = AppState();
  bool? _onboardingDone;
  bool _unlocked = false;
  bool _pinRequired = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _state.addListener(() {
      if (mounted) setState(() {});
      PlatformServices.updateWidget(
          _state.moneyRaw(_state.totalBalance), _state.moneyRaw(_state.monthExpense));
    });
    PlatformServices.initShortcuts((action) {
      // Shortcut opens app; user lands on home with Add ready.
      debugPrint('Shortcut: $action');
    });
    _init();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Relock whenever the app goes to background (PIN set only).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && _pinRequired && _unlocked) {
      setState(() => _unlocked = false);
    }
  }

  Future<void> _init() async {
    await _state.load();
    _onboardingDone = await SettingsService.onboardingDone();
    _pinRequired = await SettingsService.hasPin();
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
    if (_state.error != null && !_state.loading) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              Text(_state.error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                  onPressed: _init, child: const Text('Retry')),
            ]),
          ),
        ),
      );
    }
    if (_onboardingDone == null || _state.loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!_onboardingDone!) {
      return OnboardingScreen(
          onDone: () => setState(() => _onboardingDone = true));
    }
    if (_pinRequired && !_unlocked) {
      return PinScreen(onUnlocked: () async {
        _pinRequired = await SettingsService.hasPin();
        if (mounted) setState(() => _unlocked = true);
      });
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
        destinations: [
          NavigationDestination(
              icon: const Icon(Icons.home), label: widget.state.t('home')),
          NavigationDestination(
              icon: const Icon(Icons.list), label: widget.state.t('history')),
          NavigationDestination(
              icon: const Icon(Icons.pie_chart),
              label: widget.state.t('reports')),
          NavigationDestination(
              icon: const Icon(Icons.settings),
              label: widget.state.t('settings')),
        ],
      ),
    );
  }
}
