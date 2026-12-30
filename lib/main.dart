import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core/app_restart_service.dart';
import 'core/app_theme.dart';
import 'core/ui_style.dart';
import 'core/bill_parser.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'data/ocr_service.dart';
import 'data/platform_services.dart';
import 'data/settings_service.dart';
import 'domain/transaction.dart';
import 'presentation/screens/add_transaction_screen.dart';
import 'presentation/screens/features_screens.dart' show UdhaarScreen;
import 'presentation/screens/history_screen.dart';
import 'presentation/screens/mega_screens.dart';
import 'presentation/screens/home_screen.dart';
import 'presentation/screens/legal_screen.dart';
import 'presentation/screens/onboarding_screen.dart';
import 'presentation/screens/pin_screen.dart';
import 'presentation/screens/bill_review_screen.dart';
import 'presentation/screens/reports_screen.dart';
import 'presentation/screens/more_screens.dart' show WalletsScreen;
import 'presentation/screens/settings_screen.dart';
import 'presentation/state/app_state.dart';
import 'presentation/widgets/app_drawer.dart';
import 'presentation/widgets/liquid_glass_tab_bar.dart';
import 'presentation/widgets/voice_entry_sheet.dart';
import 'presentation/widgets/ui_patterns.dart';
import 'presentation/widgets/app_toast.dart';
import 'presentation/widgets/update_dialog.dart';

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
  bool? _termsAccepted;
  bool _unlocked = false;
  bool _pinRequired = false;
  final _navigatorKey = GlobalKey<NavigatorState>();
  int _restartCount = 0;
  StreamSubscription<List<SharedMediaFile>>? _shareSub;
  bool _handlingShare = false;
  // kharchabook://add|voice deep link (widget / QS tile) that arrived
  // before onboarding/PIN/load finished; run once the app is usable.
  String? _pendingDeepLink;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _state.addListener(() {
      if (mounted) setState(() {});
      if (!_state.loading) {
        PlatformServices.updateWidget(
          _state.money(_state.totalBalance),
          _state.money(_state.monthExpense),
          today: _state.money(_state.todayExpense),
          safe: _state.money(_state.safeToSpend),
          hidden: _state.hideBalances || (_pinRequired && !_unlocked),
        );
      }
    });
    // Defer optional platform features until after first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      PlatformServices.initShortcuts(_handleShortcut);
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
      _termsAccepted == true &&
      _onboardingDone == true &&
      (!_pinRequired || _unlocked) &&
      !_state.loading;

  /// App shortcuts (long-press icon). Ignored while onboarding is
  /// unfinished or the app is PIN-locked.
  void _handleShortcut(String action) {
    if (!_canShowReview) {
      debugPrint('Shortcut ignored (locked/loading): $action');
      return;
    }
    final ctx = _navigatorKey.currentContext;
    final nav = _navigatorKey.currentState;
    if (ctx == null || nav == null) return;
    switch (action) {
      case 'add_expense':
        nav.push(MaterialPageRoute(
            builder: (_) => AddTransactionScreen(
                state: _state, initialType: TxnType.expense)));
      case 'add_income':
        nav.push(MaterialPageRoute(
            builder: (_) => AddTransactionScreen(
                state: _state, initialType: TxnType.income)));
      case 'voice_entry':
        showVoiceEntrySheet(ctx, _state);
      case 'mega_hub':
        nav.push(MaterialPageRoute(
            builder: (_) => MegaHubScreen(state: _state)));
      case 'udhaar':
        nav.push(MaterialPageRoute(
            builder: (_) => UdhaarScreen(state: _state)));
      default:
        debugPrint('Unknown shortcut: $action');
    }
  }

  /// kharchabook://add and kharchabook://voice (widget buttons, QS
  /// tile). Cold start arrives via onGenerateRoute before load/PIN
  /// finish, so it is queued and run by [_maybeRunDeepLink].
  void _queueDeepLink(String action) {
    _pendingDeepLink = action;
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _maybeRunDeepLink());
  }

  void _maybeRunDeepLink() {
    final action = _pendingDeepLink;
    if (action == null || !_canShowReview || !mounted) return;
    _pendingDeepLink = null;
    _handleShortcut(action == 'voice' ? 'voice_entry' : 'add_expense');
  }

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
    // Shared text (SEND text/plain): receive_sharing_intent delivers
    // it as a media file of type text with the text in path. There is
    // no prefill API on the voice sheet, so show the text and open
    // typed quick-add; nothing is auto-saved.
    final texts = files
        .where((f) => f.type == SharedMediaType.text && f.path.isNotEmpty)
        .toList();
    if (texts.isNotEmpty && _canShowReview) {
      final ctx = _navigatorKey.currentContext;
      if (ctx != null && ctx.mounted) {
        final shared = texts.first.path.trim();
        AppToast.info(ctx,
            'Shared text: ${shared.length > 80 ? '${shared.substring(0, 80)}…' : shared}');
        showVoiceEntrySheet(ctx, _state);
      }
    }
    final images = files
        .where((f) => f.type == SharedMediaType.image && f.path.isNotEmpty)
        .toList();
    if (images.isEmpty || _handlingShare) {
      if (texts.isNotEmpty) {
        try {
          await ReceiveSharingIntent.instance.reset();
        } catch (_) {}
      }
      return;
    }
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
    AppToast.info(
      ctx,
      '${rows.length} scanned bill(s) waiting. Check & save when ready.',
      actionLabel: 'Review',
      onAction: _reviewPendingScanDrafts,
    );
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
      _termsAccepted = await SettingsService.termsAcceptedVersion() >=
          SettingsService.currentTermsVersion;
      _onboardingDone = await SettingsService.onboardingDone();
      _pinRequired = await SettingsService.hasPin();
    } catch (e) {
      debugPrint('settings read failed: $e');
      _termsAccepted = true;
      _onboardingDone = true; _pinRequired = false;
    }
    if (mounted) setState(() {});
    try {
      await _state.load().timeout(const Duration(seconds: 20));
    } catch (e) { debugPrint('load timeout/error: $e'); }
    if (mounted) {
      setState(() {});
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _promptPendingScanDrafts();
        _maybeRunDeepLink();
      });
    }
  }

  /// Actually restart the app so a newly picked UI style applies:
  /// Android closes the process and relaunches to Home (PIN gate
  /// first if a PIN is set), like a fresh launch. Only if the
  /// native restart is unavailable (non-Android / old build) fall
  /// back to recreating the app root in-process.
  Future<void> _restartApp() async {
    if (await AppRestartService.restartApp()) return;
    if (!mounted) return;
    setState(() {
      _restartCount++;
      if (_pinRequired) _unlocked = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppRestart(
      restart: _restartApp,
      child: MaterialApp(
      key: ValueKey(_restartCount),
      navigatorKey: _navigatorKey,
      title: 'KharchaBook',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(_state.themePreset, _state.font, _state.uiStyle),
      darkTheme: AppTheme.dark(_state.themePreset, _state.font, _state.uiStyle),
      themeMode: _state.darkMode ? ThemeMode.dark : ThemeMode.light,
      // Large-text setting: scale text 1.25x on top of the system
      // text scaler; untouched when off.
      builder: (context, child) {
        Widget result = child ?? const SizedBox();
        // Gradient UI styles paint behind the (transparent) scaffold.
        final decoration = AppTheme.backgroundDecoration(
            _state.themePreset,
            _state.darkMode ? Brightness.dark : Brightness.light,
            _state.uiStyle);
        if (decoration != null) {
          result = DecoratedBox(decoration: decoration, child: result);
        }
        if (!_state.largeText) return result;
        final mq = MediaQuery.of(context);
        final base = mq.textScaler.scale(10) / 10;
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(base * 1.25)),
          child: result,
        );
      },
      // kharchabook://add|voice deep links (widget / QS tile) arrive
      // as the initial route name; queue the action, show home.
      onGenerateRoute: (settings) {
        final name = settings.name ?? '';
        if (name.contains('kharchabook://')) {
          _queueDeepLink(name.contains('voice') ? 'voice' : 'add');
          return MaterialPageRoute(
              settings: settings, builder: (_) => _home());
        }
        return null;
      },
      home: _home(),
      ),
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
    if (_termsAccepted == null || _onboardingDone == null) {
      return const Scaffold(
          appBar: _SkeletonAppBar(), body: HomeSkeleton());
    }
    if (!_termsAccepted!) {
      return TermsGateScreen(
        onAgree: () async {
          await SettingsService.setTermsAcceptedVersion(
              SettingsService.currentTermsVersion);
          if (mounted) setState(() => _termsAccepted = true);
        },
        onCancel: () => SystemNavigator.pop(),
      );
    }
    if (!_onboardingDone!) {
      return OnboardingScreen(onDone: () {
        setState(() => _onboardingDone = true);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _promptPendingScanDrafts();
          _maybeRunDeepLink();
        });
      });
    }
    if (_pinRequired && !_unlocked) {
      return PinScreen(onUnlocked: () async {
        _pinRequired = await SettingsService.hasPin();
        if (mounted) {
          setState(() => _unlocked = true);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _promptPendingScanDrafts();
            _maybeRunDeepLink();
          });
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

class _MainShellState extends State<MainShell>
    with SingleTickerProviderStateMixin {
  int _index = 0;
  int _drawerEpoch = 0; // restarts item stagger on every open
  late final _drawerAnim = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 420));

  @override
  void initState() {
    super.initState();
    // Silent update check once the app is usable (past Terms /
    // onboarding / PIN). Offline or up-to-date = nothing shown.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) checkAndShowUpdate(context);
    });
  }

  @override
  void dispose() {
    _drawerAnim.dispose();
    super.dispose();
  }

  void _setDrawer(bool open) {
    setState(() {
      if (open) _drawerEpoch++;
    });
    if (MediaQuery.disableAnimationsOf(context)) {
      _drawerAnim.value = open ? 1 : 0;
    } else if (open) {
      _drawerAnim.forward();
    } else {
      _drawerAnim.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(
          state: widget.state,
          onSeeAll: () => setState(() => _index = 1),
          onMenu: () => _setDrawer(true)),
      HistoryScreen(state: widget.state, onMenu: () => _setDrawer(true)),
      ReportsScreen(state: widget.state, onMenu: () => _setDrawer(true)),
      WalletsScreen(
          state: widget.state,
          embedded: true,
          onMenu: () => _setDrawer(true)),
      SettingsScreen(state: widget.state, onMenu: () => _setDrawer(true)),
    ];
    final drawerWidth = (MediaQuery.sizeOf(context).width * 0.82)
        .clamp(260.0, 340.0);
    return AnimatedBuilder(
      animation: _drawerAnim,
      builder: (context, _) {
        final t = Curves.easeOutCubic.transform(_drawerAnim.value);
        return Stack(children: [
          // Main content: slides right, scales down and tilts in 3D
          // as the sidebar opens.
          Transform(
            alignment: Alignment.centerLeft,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0011)
              ..translateByDouble(drawerWidth * 0.72 * t, 0, 0, 1)
              ..rotateY(-0.22 * t)
              ..scaleByDouble(1 - 0.07 * t, 1 - 0.07 * t, 1, 1),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28 * t),
              child: Scaffold(
                extendBody: true,
                body: IndexedStack(index: _index, children: pages),
                bottomNavigationBar: LiquidGlassTabBar(
                  selectedIndex: _index,
                  onSelected: (i) => setState(() => _index = i),
                  tabs: [
                    LiquidGlassTab(
                        icon: Icons.home, label: widget.state.t('home')),
                    LiquidGlassTab(
                        icon: Icons.list, label: widget.state.t('history')),
                    LiquidGlassTab(
                        icon: Icons.pie_chart,
                        label: widget.state.t('reports')),
                    LiquidGlassTab(
                        icon: Icons.account_balance_wallet,
                        label: widget.state.t('walletsTab')),
                    LiquidGlassTab(
                        icon: Icons.settings,
                        label: widget.state.t('settings')),
                  ],
                ),
              ),
            ),
          ),
          if (_drawerAnim.value > 0)
            Positioned.fill(
              child: GestureDetector(
                onTap: () => _setDrawer(false),
                child: ColoredBox(
                    color: Colors.black.withValues(alpha: 0.38 * t)),
              ),
            ),
          // Sidebar: slides in with a 3D swing; items stagger inside.
          Positioned(
            left: -drawerWidth + drawerWidth * t,
            top: 0,
            bottom: 0,
            width: drawerWidth,
            child: Transform(
              alignment: Alignment.centerRight,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0011)
                ..rotateY(0.35 * (1 - t)),
              child: Material(
                elevation: 16 * t,
                child: AppDrawer(
                  key: ValueKey('drawer-$_drawerEpoch'),
                  state: widget.state,
                  selectedTab: _index,
                  onSelectTab: (i) => setState(() => _index = i),
                  onClose: () => _setDrawer(false),
                  width: drawerWidth,
                ),
              ),
            ),
          ),
        ]);
      },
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
