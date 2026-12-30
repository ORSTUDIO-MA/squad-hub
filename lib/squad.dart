import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'board.dart';
import 'chat.dart';
import 'avatar.dart';
import 'data.dart';
import 'pick.dart';
import 'player.dart';
import 'ui.dart';
import 'team.dart';

typedef Squad = DocumentSnapshot<Map<String, dynamic>>;

class SquadScreen extends StatefulWidget {
  final Map<String, dynamic> me;
  const SquadScreen({super.key, required this.me});
  @override
  State<SquadScreen> createState() => _SquadScreenState();
}

class _SquadScreenState extends State<SquadScreen> {
  final stream = db.collection('squads').where('members', arrayContains: uid).limit(1).snapshots();
  final name = TextEditingController();
  final tag = TextEditingController();

  @override
  void dispose() {
    name.dispose();
    tag.dispose();
    super.dispose();
  }

  Future<void> create() async {
    if (name.text.trim().isEmpty || tag.text.trim().isEmpty) return;
    await guard(context, () => db.collection('squads').add({
          'name': name.text.trim(),
          'tag': tag.text.trim(),
          'leaderId': uid,
          'members': [uid],
          'memberNames': {uid: widget.me['name']},
          'boardLocked': false,
          'createdAt': FieldValue.serverTimestamp(),
        }));
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: stream,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('${snap.error}'));
          if (!snap.hasData) return const Loading();
          if (snap.data!.docs.isNotEmpty) {
            return SquadView(squad: snap.data!.docs.first);
          }
          return Scaffold(
            appBar: AppBar(title: const Text('فتح سكواد')),
            body: ListView(padding: const EdgeInsets.all(16), children: [
              TextField(
                  controller: name,
                  maxLength: 30,
                  decoration: const InputDecoration(labelText: 'سمية السكواد')),
              TextField(
                  controller: tag,
                  maxLength: 5,
                  decoration: const InputDecoration(labelText: 'التاغ')),
              GradientButton(label: 'فتح السكواد', icon: 'create', onPressed: create),
              const Padding(
                padding: EdgeInsets.only(top: 24),
                child: Text('ولا سير للإعلانات وصيفط طلب انضمام.'),
              ),
            ]),
          );
        },
      );
}

class SquadView extends StatelessWidget {
  final Squad squad;
  const SquadView({super.key, required this.squad});

  bool get isLeader => squad['leaderId'] == uid;

  void log(WriteBatch batch, String text) =>
      batch.set(squad.reference.collection('log').doc(), {
        'text': text,
        'at': FieldValue.serverTimestamp(),
      });

  Future<void> accept(BuildContext context, DocumentSnapshot<Map<String, dynamic>> r) =>
      guard(context, () {
        final batch = db.batch();
        batch.update(squad.reference, {
          'members': FieldValue.arrayUnion([r.id]),
          'memberNames.${r.id}': r['name'],
        });
        batch.delete(r.reference);
        log(batch, 'دخل ${r['name']}');
        return batch.commit();
      });

  Future<void> remove(BuildContext context, String member) => guard(context, () {
        final batch = db.batch();
        log(batch, 'خرج ${(squad['memberNames'] as Map)[member]}');
        batch.update(squad.reference, {
          'members': FieldValue.arrayRemove([member]),
          'memberNames.$member': FieldValue.delete(),
        });
        return batch.commit();
      });

  @override
  Widget build(BuildContext context) {
    final members = List<String>.from(squad['members'] as List);
    final names = squad['memberNames'] as Map;
    return Scaffold(
      appBar: AppBar(title: Text('[${squad['tag']}] ${squad['name']}')),
      floatingActionButton: FloatingActionButton.extended(
        icon: const AppIcon('tactics'),
        label: const Text('لوحة الخطط'),
        onPressed: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => BoardScreen(squadRef: squad.reference))),
      ),
      body: ListView(padding: const EdgeInsets.only(bottom: 88), children: [
        const SizedBox(height: 12),
        Center(
          child: GestureDetector(
            onTap: isLeader
                ? () async {
                    final photo = await pickSmallPhoto(context);
                    if (photo == null || !context.mounted) return;
                    await guard(context, () => squad.reference.update({'logo': photo}));
                  }
                : null,
            child: Avatar(
                name: '${squad['name']}', photo: squad.data()?['logo'] as String?, size: 96),
          ),
        ),
        if (isLeader)
          const Text('ضغط باش تبدل شعار السكواد',
              textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 12)),
        Padding(
          padding: const EdgeInsets.all(8),
          child: Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
            for (final g in squadGoals)
              if (isLeader)
                FilterChip(
                  label: Text(g),
                  selected: (squad.data()?['goals'] as List? ?? []).contains(g),
                  onSelected: (on) => guard(
                      context,
                      () => squad.reference.update({
                            'goals': on
                                ? FieldValue.arrayUnion([g])
                                : FieldValue.arrayRemove([g])
                          })),
                )
              else if ((squad.data()?['goals'] as List? ?? []).contains(g))
                Chip(label: Text(g)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Expanded(
              child: FilledButton.icon(
                icon: const AppIcon('chat'),
                label: const Text('الدردشة'),
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) =>
                            ChatScreen(
                                squadRef: squad.reference,
                                name: '${names[uid]}',
                                canPin: isLeader))),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.tonalIcon(
                icon: const AppIcon('calendar'),
                label: const Text('الجدول'),
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) =>
                            ScheduleScreen(squadRef: squad.reference, leader: isLeader))),
              ),
            ),
          ]),
        ),
        for (final m in members)
          ListTile(
            leading: UserAvatar(key: ValueKey(m), id: m, name: '${names[m]}'),
            subtitle: m == squad['leaderId'] ? const Text('👑 القائد') : null,
            onTap: () => openPlayer(context, m, '${names[uid]}'),
            title: Text('${names[m]}'),
            trailing: isLeader && m != uid
                ? IconButton(
                    icon: const AppIcon('block'), onPressed: () => remove(context, m))
                : null,
          ),
        if (isLeader)
          StreamBuilder(
            stream: squad.reference.collection('requests').snapshots(),
            builder: (context, snap) => Column(children: [
              for (final r in snap.data?.docs ?? [])
                ListTile(
                  title: Text('طلب من ${r['name']} (${r['role']})'),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(icon: const AppIcon('check'), onPressed: () => accept(context, r)),
                    IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => guard(context, () => r.reference.delete())),
                  ]),
                ),
            ]),
          ),
        const Divider(),
        StreamBuilder(
          stream:
              squad.reference.collection('log').orderBy('at', descending: true).limit(10).snapshots(),
          builder: (context, snap) => Column(children: [
            for (final d in snap.data?.docs ?? [])
              ListTile(dense: true, title: Text('${d['text']}')),
          ]),
        ),
        TextButton(
          onPressed: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                content: Text(isLeader ? 'تمسح السكواد؟' : 'تخرج من السكواد؟'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false), child: const Text('لا')),
                  TextButton(
                      onPressed: () => Navigator.pop(context, true), child: const Text('آه')),
                ],
              ),
            );
            if (ok != true || !context.mounted) return;
            if (isLeader) {
              // نمسحو حتى الإعلان ديال السكواد
              await guard(context, () async {
                await db.doc('posts/$uid').delete();
                await squad.reference.delete();
              });
            } else {
              await remove(context, uid);
            }
          },
          child: Text(isLeader ? 'مسح السكواد' : 'الخروج من السكواد'),
        ),
      ]),
    );
  }
}
