import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'card.dart';
import 'data.dart';
import 'firebase_options.dart';
import 'guest.dart';
import 'posts.dart';
import 'profile.dart';
import 'squad.dart';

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
        theme: ThemeData(
          brightness: Brightness.dark,
          colorScheme: ColorScheme.fromSeed(seedColor: neon, brightness: Brightness.dark)
              .copyWith(
                  primary: neon, onPrimary: Colors.black, surface: const Color(0xFF0A0A0A)),
          scaffoldBackgroundColor: Colors.black,
          appBarTheme: const AppBarTheme(backgroundColor: Colors.black),
          navigationBarTheme: const NavigationBarThemeData(backgroundColor: Color(0xFF0F0F0F)),
        ),
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: StreamBuilder<User?>(
          stream: FirebaseAuth.instance.authStateChanges(),
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting) return const Loading();
            if (snap.data == null) return const LoginScreen();
            return ProfileGate(key: ValueKey(snap.data!.uid));
          },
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

  @override
  Widget build(BuildContext context) {
    final pages = [
      PostsScreen(me: widget.me),
      SquadScreen(me: widget.me),
      ProfileScreen(me: widget.me),
    ];
    return Scaffold(
      body: pages[index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) => setState(() => index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.search), label: 'الإعلانات'),
          NavigationDestination(icon: Icon(Icons.groups), label: 'السكواد ديالي'),
          NavigationDestination(icon: Icon(Icons.person), label: 'البروفايل'),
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
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(24), children: [
          const SizedBox(height: 48),
          Text(appName,
              textAlign: TextAlign.center, style: Theme.of(context).textTheme.displaySmall),
          const Text(appVersion,
              textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 12)),
          const SizedBox(height: 32),
          FilledButton.icon(
            icon: const Icon(Icons.login),
            label: const Text('دخول بجوجل'),
            onPressed: busy ? null : () => run(() => kIsWeb
                ? auth.signInWithPopup(GoogleAuthProvider())
                : auth.signInWithProvider(GoogleAuthProvider())),
          ),
          const Divider(height: 40),
          TextField(
              controller: email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'الإيميل')),
          TextField(
              controller: password,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'كلمة السر')),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: busy
                ? null
                : () => run(() => auth.signInWithEmailAndPassword(
                    email: email.text.trim(), password: password.text)),
            child: const Text('دخول'),
          ),
          TextButton(
            onPressed: busy
                ? null
                : () => run(() => auth.createUserWithEmailAndPassword(
                    email: email.text.trim(), password: password.text)),
            child: const Text('حساب جديد'),
          ),
          TextButton(
            onPressed: busy
                ? null
                : () => run(() async {
                      if (email.text.trim().isEmpty) {
                        toast(context, 'كتب الإيميل أولاً');
                        return;
                      }
                      await auth.sendPasswordResetEmail(email: email.text.trim());
                      if (context.mounted) toast(context, 'شوف الإيميل ديالك (وحتى Spam)');
                    }),
            child: const Text('نسيت كلمة السر'),
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.visibility),
            label: const Text('دخول كضيف'),
            onPressed: busy
                ? null
                : () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => const GuestScreen())),
          ),
        ]),
      ),
    );
  }
}
