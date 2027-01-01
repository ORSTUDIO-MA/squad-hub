import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'badges.dart';
import 'chat.dart';
import 'data.dart';
import 'firebase_options.dart';
import 'guest.dart';
import 'perks.dart';
import 'home.dart';
import 'profile.dart';
import 'squad.dart';
import 'social.dart';
import 'search.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  // كنخزنو المعطيات فالتيليفون باش تبان دغيا
  try {
    db.settings = const Settings(persistenceEnabled: true);
  } catch (_) {}
  Perks.start();
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: appName,
        debugShowCheckedModeBanner: false,
        theme: appTheme(),
        // فالحاسوب والتابليت التطبيق كيبقى فالوسط بعرض مريح
        builder: (context, child) => Directionality(
              textDirection: TextDirection.rtl,
              child: ColoredBox(
                color: const Color(0xFF030210),
                child: Center(
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640), child: child),
                ),
              ),
            ),
        home: Splash(
          child: StreamBuilder<User?>(
            stream: FirebaseAuth.instance.authStateChanges(),
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) return const Loading();
              if (snap.data == null) return const LoginScreen();
              return ProfileGate(key: ValueKey(snap.data!.uid));
            },
          ),
        ),
      );
}

/// بلا بروفايل كامل ما يدخلش للتطبيق
class ProfileGate extends StatefulWidget {
  const ProfileGate({super.key});
  @override
  State<ProfileGate> createState() => _ProfileGateState();
}

class _ProfileGateState extends State<ProfileGate> {
  final stream = db.doc('users/$uid').snapshots();
  final banStream = db.doc('banned/$uid').snapshots();

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: banStream,
        builder: (context, ban) => ban.data?.exists == true ? const BannedScreen() : gate(),
      );

  Widget gate() => StreamBuilder(
        stream: stream,
        builder: (context, snap) {
          if (snap.hasError) return Scaffold(body: Center(child: Text('${snap.error}')));
          if (!snap.hasData) return const Loading();
          final me = snap.data!.data();
          if (me == null) return const ProfileScreen();
          return Heartbeat(child: HomeShell(me: me));
        },
      );
}

class BannedScreen extends StatelessWidget {
  const BannedScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const AppIcon('block', size: 72),
            const SizedBox(height: 16),
            const Text('الحساب ديالك محظور', style: TextStyle(fontSize: 20)),
            TextButton(
                onPressed: () => FirebaseAuth.instance.signOut(), child: const Text('خروج')),
          ]),
        ),
      );
}

class HomeShell extends StatefulWidget {
  final Map<String, dynamic> me;
  const HomeShell({super.key, required this.me});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int index = 0;
  final opened = <int>{0};
  void go(int i) => setState(() {
        index = i;
        opened.add(i);
      });

  Widget page(int i) => switch (i) {
        0 => HomeScreen(me: widget.me, go: go),
        1 => SearchScreen(me: widget.me),
        2 => SquadScreen(me: widget.me),
        3 => ChatList(myName: '${widget.me['name']}', go: go),
        _ => ProfileScreen(me: widget.me, go: go),
      };

  NavigationDestination item(String icon, String label, [Widget Function(Widget)? wrap]) {
    final normal = AppIcon(icon, size: 26, faded: true);
    final selected = AppIcon(icon, size: 28);
    return NavigationDestination(
        icon: wrap?.call(normal) ?? normal,
        selectedIcon: wrap?.call(selected) ?? selected,
        label: label);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // الصفحات اللي تحلات كتبقى، ما كتعاودش تحمل
      body: IndexedStack(index: index, children: [
        for (var i = 0; i < 5; i++) opened.contains(i) ? page(i) : const SizedBox(),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: go,
        destinations: [
          item('home', 'الرئيسية'),
          item('search', 'البحث'),
          item('squad', 'سكوادي', (w) => RequestsBadge(child: w)),
          item('chat', 'الدردشة', (w) => UnreadBadge(child: w)),
          item('profile', 'حسابي'),
        ],
      ),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final email = TextEditingController();
  final password = TextEditingController();
  bool busy = false;
  bool hidden = true;

  Future<void> run(Future<Object?> Function() action) async {
    setState(() => busy = true);
    await guard(context, action);
    if (mounted) setState(() => busy = false);
  }

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = FirebaseAuth.instance;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
              center: Alignment(0, -.8), radius: 1.2, colors: [Color(0xFF2A1070), navy]),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: ListView(padding: const EdgeInsets.all(24), children: [
                const BrandHeader(),
                const SizedBox(height: 24),
                const Text('تسجيل الدخول',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                const Text('مرحباً بعودتك إلى فريقك',
                    textAlign: TextAlign.center, style: TextStyle(color: muted)),
                const SizedBox(height: 20),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.black87,
                      padding: const EdgeInsets.all(16)),
                  icon: const Text('G',
                      style: TextStyle(
                          color: Color(0xFF4285F4), fontSize: 22, fontWeight: FontWeight.w900)),
                  label: const Text('المتابعة باستخدام Google'),
                  onPressed: busy
                      ? null
                      : () => run(() => kIsWeb
                          ? auth.signInWithPopup(GoogleAuthProvider())
                          : auth.signInWithProvider(GoogleAuthProvider())),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Text('أو', textAlign: TextAlign.center, style: TextStyle(color: muted)),
                ),
                TextField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                        labelText: 'البريد الإلكتروني', prefixIcon: Icon(Icons.mail_outline))),
                const SizedBox(height: 12),
                TextField(
                    controller: password,
                    obscureText: hidden,
                    decoration: InputDecoration(
                        labelText: 'كلمة المرور',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                            onPressed: () => setState(() => hidden = !hidden),
                            icon: AppIcon(hidden ? 'eye' : 'eye_off')))),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    onPressed: busy
                        ? null
                        : () => run(() async {
                              if (email.text.trim().isEmpty) {
                                toast(context, 'كتب الإيميل أولاً');
                                return;
                              }
                              await auth.sendPasswordResetEmail(email: email.text.trim());
                              if (context.mounted) {
                                toast(context, 'شوف الإيميل ديالك (وحتى Spam)');
                              }
                            }),
                    child: const Text('نسيت كلمة السر؟'),
                  ),
                ),
                GradientButton(
                  label: 'تسجيل الدخول',
                  onPressed: busy
                      ? null
                      : () => run(() => auth.signInWithEmailAndPassword(
                          email: email.text.trim(), password: password.text)),
                ),
                TextButton(
                  onPressed: busy
                      ? null
                      : () => run(() => auth.createUserWithEmailAndPassword(
                          email: email.text.trim(), password: password.text)),
                  child: const Text('ليس لديك حساب؟ إنشاء حساب'),
                ),
                OutlinedButton.icon(
                  icon: const AppIcon('eye'),
                  label: const Text('دخول كضيف'),
                  onPressed: busy
                      ? null
                      : () => Navigator.push(
                          context, MaterialPageRoute(builder: (_) => const GuestScreen())),
                ),
                const SizedBox(height: 8),
                const Text(appVersion,
                    textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 11)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
