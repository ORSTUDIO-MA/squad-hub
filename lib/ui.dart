import 'package:flutter/material.dart';

const purple = Color(0xFF7B2FF7);
const cyan = Color(0xFF19C3F5);
const navy = Color(0xFF07061C);
const panel = Color(0xFF12103A);
const line = Color(0xFF2E2A78);
const muted = Color(0xFFA3A6C8);
const brand = LinearGradient(colors: [purple, cyan]);
const appVersion = 'V1.16.0';

ThemeData appTheme() => ThemeData(
      brightness: Brightness.dark,
      fontFamily: 'Tajawal',
      colorScheme: ColorScheme.fromSeed(seedColor: purple, brightness: Brightness.dark).copyWith(
          primary: const Color(0xFF8B5CFF), onPrimary: Colors.white, secondary: cyan, surface: panel),
      scaffoldBackgroundColor: navy,
      appBarTheme: const AppBarTheme(backgroundColor: navy, surfaceTintColor: Colors.transparent),
      navigationBarTheme: const NavigationBarThemeData(
          backgroundColor: Color(0xFF0B0928), indicatorColor: line, height: 68),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: panel,
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: line)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: cyan)),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );

/// أيقونة من ورقة الأيقونات ديال Squad Hub
class AppIcon extends StatelessWidget {
  final String name;
  final double size;
  final bool faded;
  const AppIcon(this.name, {super.key, this.size = 24, this.faded = false});
  @override
  Widget build(BuildContext context) => Image.asset('assets/i/$name.png',
      width: size,
      height: size,
      opacity: faded ? const AlwaysStoppedAnimation(.55) : null);
}

class Wordmark extends StatelessWidget {
  final double size;
  const Wordmark({super.key, this.size = 32});
  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
        fontSize: size, fontWeight: FontWeight.w900, letterSpacing: 1, color: Colors.white);
    return Row(textDirection: TextDirection.ltr, mainAxisSize: MainAxisSize.min, children: [
      Text('SQUAD ', style: style),
      ShaderMask(
          shaderCallback: (r) => brand.createShader(r), child: Text('HUB', style: style)),
    ]);
  }
}

class BrandHeader extends StatelessWidget {
  final double logo;
  const BrandHeader({super.key, this.logo = 110});
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Image.asset('assets/logo.png', width: logo, height: logo),
        const SizedBox(height: 10),
        Wordmark(size: logo * .3),
        const Text('FIND YOUR SQUAD. PLAN. WIN.',
            textDirection: TextDirection.ltr,
            style: TextStyle(color: muted, fontSize: 11, letterSpacing: 2.5)),
      ]);
}

/// عنوان فالأعلى فيه اللوغو
AppBar brandBar({List<Widget>? actions, Widget? leading}) => AppBar(
      leading: leading,
      title: const Row(mainAxisSize: MainAxisSize.min, children: [
        Image(image: AssetImage('assets/logo.png'), width: 34, height: 34),
        SizedBox(width: 8),
        Wordmark(size: 20),
      ]),
      actions: actions,
    );

BoxDecoration cardBox([Color border = line]) => BoxDecoration(
    color: panel, borderRadius: BorderRadius.circular(20), border: Border.all(color: border));

BoxDecoration heroBox() => BoxDecoration(
      gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF3B1791), Color(0xFF0C0A30)]),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: purple),
    );

/// أيقونة وسط مربع مضوي
class IconTile extends StatelessWidget {
  final String name;
  final double size;
  const IconTile(this.name, {super.key, this.size = 52});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF241066), Color(0xFF0D1440)]),
          borderRadius: BorderRadius.circular(size * .3),
          border: Border.all(color: purple),
        ),
        child: AppIcon(name, size: size * .68),
      );
}

class GradientButton extends StatelessWidget {
  final String label;
  final String? icon;
  final VoidCallback? onPressed;
  const GradientButton({super.key, required this.label, this.icon, this.onPressed});
  @override
  Widget build(BuildContext context) => Opacity(
        opacity: onPressed == null ? .5 : 1,
        child: DecoratedBox(
          decoration: BoxDecoration(gradient: brand, borderRadius: BorderRadius.circular(14)),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onPressed,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (icon != null) ...[
                        ColorFiltered(
                            colorFilter:
                                const ColorFilter.mode(Colors.white, BlendMode.srcIn),
                            child: AppIcon(icon!, size: 18)),
                        const SizedBox(width: 8),
                      ],
                      Text(label,
                          style: const TextStyle(
                              color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
                    ]),
              ),
            ),
          ),
        ),
      );
}

/// اللوغو كيبان هو الأول قبل التسجيل
class Splash extends StatefulWidget {
  final Widget child;
  const Splash({super.key, required this.child});
  @override
  State<Splash> createState() => _SplashState();
}

class _SplashState extends State<Splash> {
  bool done = false;
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => done = true);
    });
  }

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: done
            ? widget.child
            : const Scaffold(body: Center(child: BrandHeader(logo: 160))),
      );
}
