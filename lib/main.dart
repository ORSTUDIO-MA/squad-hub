import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'data.dart';
import 'firebase_options.dart';
import 'guest.dart';
import 'home.dart';
import 'posts.dart';
import 'profile.dart';
import 'squad.dart';
import 'team.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: appName,
        debugShowCheckedModeBanner: false,
        theme: appTheme(),
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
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

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: stream,
        builder: (context, snap) {
          if (snap.hasError) return Scaffold(body: Center(child: Text('${snap.error}')));
          if (!snap.hasData) return const Loading();
          final me = snap.data!.data();
          if (me == null) return const ProfileScreen();
          return HomeShell(me: me);
        },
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
  void go(int i) => setState(() => index = i);

  NavigationDestination item(String icon, String label) => NavigationDestination(
      icon: Opacity(opacity: .55, child: AppIcon(icon, size: 26)),
      selectedIcon: AppIcon(icon, size: 28),
      label: label);

  @override
  Widget build(BuildContext context) {
    final page = switch (index) {
      0 => HomeScreen(me: widget.me, go: go),
      1 => PostsScreen(me: widget.me),
      2 => SquadScreen(me: widget.me),
      3 => ChatTab(go: go),
      _ => ProfileScreen(me: widget.me, go: go),
    };
    return Scaffold(
      body: page,
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: go,
        destinations: [
          item('home', 'الرئيسية'),
          item('search', 'البحث'),
          item('squad', 'سكوادي'),
          item('chat', 'الدردشة'),
          item('profile', 'حسابي'),
        ],
      ),
    );
  }
}

class ChatTab extends StatefulWidget {
  final ValueChanged<int> go;
  const ChatTab({super.key, required this.go});
  @override
  State<ChatTab> createState() => _ChatTabState();
}

class _ChatTabState extends State<ChatTab> {
  final stream = db.collection('squads').where('members', arrayContains: uid).limit(1).snapshots();

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: stream,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('${snap.error}'));
          if (!snap.hasData) return const Loading();
          if (snap.data!.docs.isEmpty) {
            return Scaffold(
              appBar: brandBar(),
              body: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const AppIcon('chat', size: 72),
                  const SizedBox(height: 12),
                  const Text('الدردشة كتحل ملي تدخل لشي سكواد'),
                  const SizedBox(height: 16),
                  GradientButton(label: 'سكوادي', icon: 'squad', onPressed: () => widget.go(2)),
                ]),
              ),
            );
          }
          final squad = snap.data!.docs.first;
          return ChatScreen(
              squadRef: squad.reference, name: '${(squad['memberNames'] as Map)[uid]}');
        },
      );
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
