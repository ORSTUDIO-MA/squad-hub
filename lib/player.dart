import 'package:flutter/material.dart';

import 'avatar.dart';
import 'chat.dart';
import 'data.dart';
import 'squads_hub.dart';
import 'perks.dart';
import 'social.dart';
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
            Widget tile(String icon, String title, Object? value) => Container(
                  padding: const EdgeInsets.all(12),
                  decoration: cardBox(),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    AppIcon(icon, size: 30),
                    const SizedBox(height: 4),
                    Text(title, style: const TextStyle(color: muted, fontSize: 12)),
                    Text('${value ?? '—'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                  ]),
                );
            return ListView(padding: const EdgeInsets.all(12), children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: heroBox(),
                child: Column(children: [
                  Avatar(
                      id: widget.id,
                      frame: p['frame'] as String?,
                      name: name,
                      photo: p['photo'] as String?,
                      size: 120),
                  const SizedBox(height: 10),
                  PlanName(widget.id, name,
                      center: true,
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                  Text('$gameName ID: ${p['gameId']}', style: const TextStyle(color: cyan)),
                  const SizedBox(height: 4),
                  OnlineDot(isOnline(p['lastSeen'])),
                  const SizedBox(height: 8),
                  Wrap(alignment: WrapAlignment.center, spacing: 6, children: [
                    for (final t in traits) Chip(label: Text(t)),
                  ]),
                ]),
              ),
              const SizedBox(height: 10),
              GridView.count(
                crossAxisCount: 2,
                childAspectRatio: 1.5,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  tile('crosshair', 'الرول', p['role']),
                  tile('level', 'المستوى', p['level']),
                  tile('map_pin', 'البلد', p['country']),
                  tile('chat', 'اللغة', p['lang']),
                  tile('history', 'وقت اللعب', p['time']),
                  tile('tactics', 'المود', p['mode']),
                ],
              ),
              const SizedBox(height: 12),
              if (widget.id != uid) ...[
                GradientButton(
                    label: 'راسل',
                    icon: 'chat',
                    onPressed: () =>
                        openPrivateChat(context, widget.id, name, widget.myName)),
                const SizedBox(height: 8),
                InviteButton(id: widget.id, name: name),
                const SizedBox(height: 8),
                FriendButton(id: widget.id),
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
