import 'package:flutter/material.dart';
import 'data.dart';
import 'local_tts.dart';
import 'app_lock.dart';
import 'widgets.dart';
import 'screens/home.dart';
import 'screens/flashcard.dart';
import 'screens/chat.dart';
import 'screens/speak.dart';
import 'screens/listening.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Store.i.load();
  await AppLockStore.init();
  Store.i.attachAiCache();
  Store.i.ensureHsk();
  // Đã tải giọng AI offline → luôn dùng giọng đó thay cho giọng máy.
  if (Store.i.voiceSource == 'device' && await LocalTts.isReady()) {
    Store.i.voiceSource = 'local';
    await Store.i.saveSettings(notify: false);
  }
  if (Store.i.voiceSource == 'local') LocalTts.warmUp();
  Store.i.openReviewIfDue();
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      scaffoldMessengerKey: messengerKey,
      builder: (context, child) => AppLock(child: child ?? const SizedBox()),
      title: 'Học Trung Anh AI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: C.red, primary: C.red, surface: C.bg),
        scaffoldBackgroundColor: C.bg,
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(44, 48),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: C.bg,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.line)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: C.line)),
        ),
      ),
      home: const Shell(),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  DateTime? _pausedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Quay lại app sau ≥ 20 phút → mở ôn thẻ nếu có thẻ đến hạn.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _pausedAt = DateTime.now();
    if (state == AppLifecycleState.resumed && _pausedAt != null &&
        DateTime.now().difference(_pausedAt!) >= const Duration(minutes: 20)) {
      Navigator.of(context).popUntil((r) => r.isFirst);
      Store.i.openReviewIfDue();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.i,
      builder: (context, _) {
        final s = Store.i;
        const pages = [HomeScreen(), FlashcardScreen(), ListeningScreen(), ChatScreen(), SpeakScreen()];
        return Scaffold(
          body: SafeArea(child: IndexedStack(index: s.tab, children: pages)),
          bottomNavigationBar: NavigationBar(
            selectedIndex: s.tab,
            onDestinationSelected: s.go,
            backgroundColor: Colors.white,
            indicatorColor: C.redBg,
            destinations: [
              _d(Ico.home, 'Trang chủ'),
              _d(Ico.cards, 'Thẻ từ'),
              _d(Ico.headphones, 'Luyện nghe'),
              _d(Ico.chat, 'Hội thoại'),
              _d(Ico.mic, 'Luyện nói'),
            ],
          ),
        );
      },
    );
  }

  NavigationDestination _d(String ico, String label) => NavigationDestination(
        icon: SIcon(ico, color: C.muted),
        selectedIcon: SIcon(ico, color: C.red),
        label: label,
      );
}
