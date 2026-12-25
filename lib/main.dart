import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'core/app_theme.dart';
import 'core/bill_parser.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'data/ocr_service.dart';
import 'data/platform_services.dart';
import 'data/settings_service.dart';
import 'presentation/screens/history_screen.dart';
import 'presentation/screens/home_screen.dart';
import 'presentation/screens/onboarding_screen.dart';
import 'presentation/screens/pin_screen.dart';
import 'presentation/screens/bill_review_screen.dart';
import 'presentation/screens/reports_screen.dart';
import 'presentation/screens/settings_screen.dart';
import 'presentation/state/app_state.dart';
import 'presentation/widgets/app_drawer.dart';
import 'presentation/widgets/liquid_glass_tab_bar.dart';
import 'presentation/widgets/ui_patterns.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (d) => debugPrint('FlutterError: ${d.exception}');
  ErrorWidget.builder = (d) => const Material(
      child: Center(child: Text('Something went wrong. Restart the app.')));
  runZonedGuarded(() => runApp(const KharchaBookApp()),
      (e, st) => debugPrint('Uncaught: $e\n$st'));
}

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
  final _navigatorKey = GlobalKey<NavigatorState>();
  StreamSubscription<List<SharedMediaFile>>? _shareSub;
  bool _handlingShare = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _state.addListener(() {
      if (mounted) setState(() {});
      if (!_state.loading) {
        PlatformServices.updateWidget(
            _state.moneyRaw(_state.totalBalance), _state.moneyRaw(_state.monthExpense));
      }
    });
    // Defer optional platform features until after first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      PlatformServices.initShortcuts((action) => debugPrint('Shortcut: $action'));
      _initShareImport();
    });
    _init();
  }

  @override
  void dispose() {
    _shareSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Share-to-app: GPay/PhonePe/Paytm screenshot -> Share -> KharchaBook.
  /// The review screen opens straight away (there is no drafts page any
  /// more); if the app is PIN-locked or onboarding is not done, the
  /// scan is held and offered for review after unlock. Nothing
  /// auto-saves, and a failure here must never affect startup.
  bool get _canShowReview =>
      _onboardingDone == true &&
      (!_pinRequired || _unlocked) &&
      !_state.loading;

  void _initShareImport() {
    try {
      _shareSub = ReceiveSharingIntent.instance
          .getMediaStream()
          .listen(_handleShared, onError: (e) => debugPrint('share: $e'));
      ReceiveSharingIntent.instance
          .getInitialMedia()
          .then(_handleShared)
          .catchError((e) => debugPrint('share initial: $e'));
    } catch (e) {
      debugPrint('share import unavailable: $e');
    }
  }

  Future<void> _handleShared(List<SharedMediaFile> files) async {
    final images = files
        .where((f) => f.type == SharedMediaType.image && f.path.isNotEmpty)
        .toList();
    if (images.isEmpty || _handlingShare) return;
    _handlingShare = true;
    try {
      for (final f in images) {
        try {
          final dest = await OcrService.copyToAttachments(f.path);
          final scanned = await OcrService.scanImage(dest);
          if (scanned == null) continue;
          final parsed = _state.learnedBill(scanned);
          if (_canShowReview) {
            await _navigatorKey.currentState?.push<bool>(MaterialPageRoute(
                builder: (_) => BillReviewScreen(
                    state: _state, parsed: parsed, imagePath: dest)));
          } else {
            await OcrService.saveScanDraft(dest, parsed, source: 'share');
          }
        } catch (e) {
          debugPrint('shared image failed: $e');
        }
      }
    } finally {
      _handlingShare = false;
      try {
        await ReceiveSharingIntent.instance.reset();
      } catch (_) {}
      await _state.refresh();
    }
  }

  /// Scans held while locked (or left over from the old drafts inbox):
  /// offer them once after unlock instead of losing them.
  void _promptPendingScanDrafts() {
    final rows = _state.features['scan_drafts'] ?? [];
    if (rows.isEmpty || !_canShowReview) return;
    final ctx = _navigatorKey.currentContext;
    if (ctx == null || !ctx.mounted) return;
    ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
      content: Text(
          '${rows.length} scanned bill(s) waiting. Check & save when ready.'),
      action: SnackBarAction(
          label: 'Review', onPressed: _reviewPendingScanDrafts),
    ));
  }

  Future<void> _reviewPendingScanDrafts() async {
    for (final r in List.of(_state.features['scan_drafts'] ?? [])) {
      ParsedBill parsed;
      try {
        parsed = ParsedBill.fromJson(Map<String, dynamic>.from(
            jsonDecode((r['parsedJson'] ?? '') as String) as Map));
      } catch (_) {
        parsed = BillParser.parse((r['raw'] ?? '') as String);
      }
      final saved =
          await _navigatorKey.currentState?.push<bool>(MaterialPageRoute(
              builder: (_) => BillReviewScreen(
                    state: _state,
                    parsed: parsed,
                    imagePath: (r['imagePath'] ?? '') as String,
                    scanDraftId: r['id'] as int,
                  )));
      await _state.refresh();
      if (saved != true) break; // backed out: ask again next unlock
    }
  }

  /// Relock whenever the app goes to background (PIN set only).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && _pinRequired && _unlocked) {
      setState(() => _unlocked = false);
    }
  }

  Future<void> _init() async {
    // Onboarding/PIN flags first (fast), so Home/History can show
    // skeleton placeholders while the database load runs.
    try {
      _onboardingDone = await SettingsService.onboardingDone();
      _pinRequired = await SettingsService.hasPin();
    } catch (e) {
      debugPrint('settings read failed: $e');
      _onboardingDone = true; _pinRequired = false;
    }
    if (mounted) setState(() {});
    try {
      await _state.load().timeout(const Duration(seconds: 20));
    } catch (e) { debugPrint('load timeout/error: $e'); }
    if (mounted) {
      setState(() {});
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _promptPendingScanDrafts());
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'KharchaBook',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(_state.themePreset, _state.font),
      darkTheme: AppTheme.dark(_state.themePreset, _state.font),
      themeMode: _state.darkMode ? ThemeMode.dark : ThemeMode.light,
      home: _home(),
    );
  }

  Widget _home() {
    if (_state.error != null && !_state.loading) {
      return Builder(
          builder: (context) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.error_outline,
                  size: 64, color: Theme.of(context).colorScheme.error),
              const SizedBox(height: 16),
              Text(_state.error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                  onPressed: _init, child: const Text('Retry')),
            ]),
          ),
        ),
          ));
    }
    if (_onboardingDone == null) {
      return const Scaffold(
          appBar: _SkeletonAppBar(), body: HomeSkeleton());
    }
    if (!_onboardingDone!) {
      return OnboardingScreen(onDone: () {
        setState(() => _onboardingDone = true);
        WidgetsBinding.instance
            .addPostFrameCallback((_) => _promptPendingScanDrafts());
      });
    }
    if (_pinRequired && !_unlocked) {
      return PinScreen(onUnlocked: () async {
        _pinRequired = await SettingsService.hasPin();
        if (mounted) {
          setState(() => _unlocked = true);
          WidgetsBinding.instance
              .addPostFrameCallback((_) => _promptPendingScanDrafts());
        }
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
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  void _openDrawer() => _scaffoldKey.currentState?.openDrawer();

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(
          state: widget.state,
          onSeeAll: () => setState(() => _index = 1),
          onMenu: _openDrawer),
      HistoryScreen(state: widget.state, onMenu: _openDrawer),
      ReportsScreen(state: widget.state, onMenu: _openDrawer),
      SettingsScreen(state: widget.state, onMenu: _openDrawer),
    ];
    return Scaffold(
      key: _scaffoldKey,
      drawer: AppDrawer(
        state: widget.state,
        selectedTab: _index,
        onSelectTab: (i) => setState(() => _index = i),
      ),
      // Content scrolls under the floating glass bar so the blur has
      // something to frost; tab screens pad their lists by
      // kLiquidGlassBarClearance so nothing hides behind it.
      extendBody: true,
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: LiquidGlassTabBar(
        selectedIndex: _index,
        onSelected: (i) => setState(() => _index = i),
        tabs: [
          LiquidGlassTab(icon: Icons.home, label: widget.state.t('home')),
          LiquidGlassTab(icon: Icons.list, label: widget.state.t('history')),
          LiquidGlassTab(
              icon: Icons.pie_chart, label: widget.state.t('reports')),
          LiquidGlassTab(
              icon: Icons.settings, label: widget.state.t('settings')),
        ],
      ),
    );
  }
}

class _SkeletonAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _SkeletonAppBar();
  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
  @override
  Widget build(BuildContext context) => AppBar(title: const Text('KharchaBook'));
}
