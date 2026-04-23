import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'firebase_options.dart';
import 'providers/auth_provider.dart' as auth_prov;
import 'providers/bible_provider.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/record_screen.dart';
import 'screens/settings_screen.dart';

// 桌機版寬度門檻
const _kDesktopBreakpoint = 720.0;
// 內容區最大寬度（桌機）
const _kContentMaxWidth = 900.0;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => auth_prov.AuthProvider()),
        ChangeNotifierProvider(create: (_) => BibleProvider()..load()),
      ],
      child: const BibleApp(),
    ),
  );
}

class BibleApp extends StatelessWidget {
  const BibleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '征服白波',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1565C0),
          brightness: Brightness.light,
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1565C0),
          brightness: Brightness.dark,
        ),
      ),
      themeMode: ThemeMode.system,
      home: const _AuthGate(),
    );
  }
}

/// 根據登入狀態決定顯示登入頁或主畫面
class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<auth_prov.AuthProvider>();
    if (!auth.isSignedIn && auth.isHandlingCallback) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return auth.isSignedIn ? const MainNavigation() : const LoginScreen();
  }
}

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _currentIndex = 0;

  static const _labels = ['首頁', '紀錄', '設定'];
  static const _icons = [
    Icons.home_outlined,
    Icons.edit_note_outlined,
    Icons.settings_outlined,
  ];
  static const _selectedIcons = [
    Icons.home,
    Icons.edit_note,
    Icons.settings,
  ];

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= _kDesktopBreakpoint;

    final pages = const [HomeScreen(), RecordScreen(), SettingsScreen()];

    if (isDesktop) {
      // ── 桌機版：左側 NavigationRail ──────────────────────
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _currentIndex,
              onDestinationSelected: (i) =>
                  setState(() => _currentIndex = i),
              labelType: NavigationRailLabelType.all,
              leading: const SizedBox(height: 16),
              destinations: List.generate(
                3,
                (i) => NavigationRailDestination(
                  icon: Icon(_icons[i]),
                  selectedIcon: Icon(_selectedIcons[i]),
                  label: Text(_labels[i]),
                ),
              ),
            ),
            const VerticalDivider(width: 1),
            // 內容區：置中 + 限制最大寬度
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints:
                      const BoxConstraints(maxWidth: _kContentMaxWidth),
                  child: IndexedStack(
                    index: _currentIndex,
                    children: pages,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    // ── 手機版：底部 NavigationBar ────────────────────────
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: pages,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (i) => setState(() => _currentIndex = i),
        destinations: List.generate(
          3,
          (i) => NavigationDestination(
            icon: Icon(_icons[i]),
            selectedIcon: Icon(_selectedIcons[i]),
            label: _labels[i],
          ),
        ),
      ),
    );
  }
}
