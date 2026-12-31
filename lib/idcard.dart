import 'package:flutter/material.dart';

import 'avatar.dart';
import 'data.dart';
import 'identity.dart';
import 'perks.dart';
import 'ui.dart';

/// بطاقة اللاعب: دير ليها سكرين وشاركها
class IdCardScreen extends StatelessWidget {
  final Map<String, dynamic> me;
  final String? squad;
  const IdCardScreen({super.key, required this.me, this.squad});

  Widget line3(String title, Object? value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(title, style: const TextStyle(color: muted)),
          Text('${value ?? '—'}', style: const TextStyle(fontWeight: FontWeight.w900)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final name = '${me['name']}';
    final color = planColors[Perks.of(uid)] ?? purple;
    return Scaffold(
      appBar: AppBar(title: const Text('بطاقة اللاعب')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                    gradient: bannerGradient(uid, me['banner']),
                    borderRadius: BorderRadius.circular(28)),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                      color: navy, borderRadius: BorderRadius.circular(25)),
                  child: Column(children: [
                    const Image(image: AssetImage('assets/logo.png'), width: 56, height: 56),
                    const Wordmark(size: 20),
                    const SizedBox(height: 14),
                    Avatar(
                        id: uid,
                        frame: me['frame'] as String?,
                        name: name,
                        photo: me['photo'] as String?,
                        size: 140),
                    const SizedBox(height: 10),
                    PlanName(uid, name,
                        center: true,
                        style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
                    Text('ID: ${me['gameId']}',
                        textDirection: TextDirection.ltr,
                        style: TextStyle(fontSize: 18, color: color, letterSpacing: 1.5)),
                    const Divider(height: 28),
                    line3('اللعبة', gameName),
                    line3('الرول', me['role']),
                    line3('المستوى', me['level']),
                    line3('البلد', me['country']),
                    if (squad != null) line3('السكواد', squad),
                  ]),
                ),
              ),
              const SizedBox(height: 16),
              const Text('دير سكرين وشاركها مع صحابك',
                  style: TextStyle(color: muted)),
            ]),
          ),
        ),
      ),
    );
  }
}
