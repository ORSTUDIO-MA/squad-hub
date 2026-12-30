import 'package:flutter/material.dart';

import 'avatar.dart';
import 'chat.dart';
import 'data.dart';
import 'ui.dart';

/// بروفايل لاعب آخر
class PlayerScreen extends StatefulWidget {
  final String id;
  final String myName;
  const PlayerScreen({super.key, required this.id, required this.myName});
  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  late final user = db.doc('users/${widget.id}').get();

  static void open(BuildContext context, String id, String myName) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => PlayerScreen(id: id, myName: myName)));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: brandBar(),
        body: FutureBuilder(
          future: user,
          builder: (context, snap) {
            if (snap.hasError) return Center(child: Text('${snap.error}'));
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final p = snap.data!.data();
            if (p == null) return const Center(child: Text('هاد الحساب ما بقاش'));
            final name = '${p['name']}';
            final traits = List<String>.from(p['traits'] as List? ?? []);
            Widget row(String icon, String title, Object? value) => ListTile(
                  leading: AppIcon(icon, size: 30),
                  title: Text(title, style: const TextStyle(color: muted, fontSize: 12)),
                  subtitle: Text('${value ?? '—'}',
                      style: const TextStyle(
                          color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
                );
            return ListView(padding: const EdgeInsets.all(16), children: [
              Center(child: Avatar(name: name, photo: p['photo'] as String?, size: 120)),
              const SizedBox(height: 10),
              Text(name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              Wrap(alignment: WrapAlignment.center, spacing: 6, children: [
                for (final t in traits) Chip(label: Text(t)),
              ]),
              row('controller', 'ID ديال $gameName', p['gameId']),
              row('crosshair', 'الرول', p['role']),
              row('level', 'المستوى', p['level']),
              row('map_pin', 'البلد', p['country']),
              row('chat', 'اللغة', p['lang']),
              row('history', 'وقت اللعب', p['time']),
              row('tactics', 'المود', p['mode']),
              const SizedBox(height: 12),
              if (widget.id != uid) ...[
                GradientButton(
                    label: 'راسل',
                    icon: 'chat',
                    onPressed: () =>
                        openPrivateChat(context, widget.id, name, widget.myName)),
                TextButton(
                    onPressed: () => report(context, 'user/${widget.id}', about: widget.id),
                    child: const Text('بلاغ')),
              ],
            ]);
          },
        ),
      );
}

void openPlayer(BuildContext context, String id, String myName) =>
    _PlayerScreenState.open(context, id, myName);
