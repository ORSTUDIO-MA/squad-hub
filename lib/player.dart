import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'chat.dart';
import 'data.dart';
import 'squads_hub.dart';
import 'social.dart';
import 'identity.dart';
import 'ranking.dart';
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
  late final squads =
      db.collection('squads').where('members', arrayContains: widget.id).limit(1).get();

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
              PlayerHero(
                  id: widget.id,
                  data: p,
                  extra: Text('$gameName ID: ${p['gameId']}',
                      style: const TextStyle(color: cyan))),
              if ((p['bio'] as String? ?? '').isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: cardBox(),
                  child: Text('${p['bio']}', style: const TextStyle(height: 1.6)),
                ),
              const SizedBox(height: 10),
              GridView.count(
                crossAxisCount: 3,
                childAspectRatio: 1.1,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  tile('chat', 'اللغة', p['lang']),
                  tile('history', 'وقت اللعب', p['time']),
                  tile('tactics', 'المود', p['mode']),
                ],
              ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                      icon: const AppIcon('copy', size: 18),
                      label: const Text('نسخ الـ ID'),
                      onPressed: () => copyText(context, '${p['gameId']}', 'تنسخ الـ ID')),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                      icon: const AppIcon('send', size: 18),
                      label: const Text('مشاركة'),
                      onPressed: () => copyText(
                          context,
                          '$name · $gameName ID: ${p['gameId']} · ${p['role']} · ${p['level']}',
                          'تنسخ البروفايل')),
                ),
              ]),
              if (widget.id != uid && !isOnline(p['lastSeen']) && p['lastSeen'] != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('آخر ظهور ${lastSeen(p['lastSeen'])}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: muted, fontSize: 12)),
                ),
              FutureBuilder(
                future: squads,
                builder: (context, result) {
                  final docs = result.data?.docs ?? [];
                  if (docs.isEmpty) return const SizedBox();
                  final squad = docs.first;
                  return Column(children: [
                    SquadCard(
                        squad: squad.data(),
                        action: Text(
                            squad['leaderId'] == widget.id ? '👑 القائد ديال السكواد' : 'عضو',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: cyan))),
                    SquadTrophies(squadId: squad.id),
                  ]);
                },
              ),
              const SizedBox(height: 4),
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

Future<void> copyText(BuildContext context, String text, String done) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) toast(context, done);
}

String lastSeen(Object? value) {
  if (value is! Timestamp) return '';
  final diff = DateTime.now().difference(value.toDate());
  if (diff.inMinutes < 60) return 'هادي ${diff.inMinutes} دقيقة';
  if (diff.inHours < 24) return 'هادي ${diff.inHours} ساعة';
  return 'هادي ${diff.inDays} يوم';
}

void openPlayer(BuildContext context, String id, String myName) =>
    _PlayerScreenState.open(context, id, myName);
