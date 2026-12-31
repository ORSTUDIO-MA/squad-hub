import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'avatar.dart';
import 'data.dart';
import 'player.dart';
import 'squad.dart';
import 'perks.dart';
import 'ui.dart';

class SectionTitle extends StatelessWidget {
  final String icon;
  final String text;
  const SectionTitle(this.icon, this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
        child: Row(children: [
          AppIcon(icon),
          const SizedBox(width: 8),
          Text(text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        ]),
      );
}

/// بطاقة لاعب
class PersonCard extends StatelessWidget {
  final String id;
  final String name;
  final String subtitle;
  final bool highlight;
  final VoidCallback? onTap;
  final List<Widget> actions;
  const PersonCard({
    super.key,
    required this.id,
    required this.name,
    required this.subtitle,
    this.highlight = false,
    this.onTap,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: cardBox(highlight ? purple : line),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          leading: UserAvatar(key: ValueKey(id), id: id, name: name, size: 48),
          title: PlanName(id, name, style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text(subtitle, style: const TextStyle(color: muted)),
          onTap: onTap,
          trailing: Row(mainAxisSize: MainAxisSize.min, children: actions),
        ),
      );
}

/// بطاقة سكواد
class SquadCard extends StatelessWidget {
  final Map<String, dynamic> squad;
  final Widget action;
  final VoidCallback? onLeader;
  const SquadCard({super.key, required this.squad, required this.action, this.onLeader});

  @override
  Widget build(BuildContext context) {
    final goals = List<String>.from(squad['goals'] as List? ?? []);
    final count = (squad['members'] as List).length;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: heroBox(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Avatar(name: '${squad['name']}', photo: squad['logo'] as String?, size: 64),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              PlanName('${squad['leaderId']}', '[${squad['tag']}] ${squad['name']}',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
              Row(children: [
                const AppIcon('players', size: 18),
                const SizedBox(width: 6),
                Text('$count لاعبين', style: const TextStyle(color: cyan)),
              ]),
            ]),
          ),
          if (onLeader != null)
            IconButton(
                tooltip: 'القائد', onPressed: onLeader, icon: const AppIcon('crown', size: 28)),
        ]),
        if (goals.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(spacing: 6, runSpacing: 6, children: [
              for (final g in goals) Chip(label: Text(g)),
            ]),
          ),
        const SizedBox(height: 10),
        action,
      ]),
    );
  }
}

/// لائحة السكوادات مع طلب الانضمام
class SquadDirectory extends StatefulWidget {
  final Map<String, dynamic> me;
  /// يلا جا البحث من برا ما كنبينوش الخانة
  final String? query;
  final String? goal;
  const SquadDirectory({super.key, required this.me, this.query, this.goal});
  @override
  State<SquadDirectory> createState() => _SquadDirectoryState();
}

class _SquadDirectoryState extends State<SquadDirectory> {
  final stream = db.collection('squads').limit(30).snapshots();
  String search = '';

  @override
  Widget build(BuildContext context) => Column(children: [
        if (widget.query == null) const SectionTitle('search', 'قلب على سكواد'),
        if (widget.query == null)
          Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: TextField(
              onChanged: (v) => setState(() => search = v.trim().toLowerCase()),
              decoration: const InputDecoration(hintText: 'السمية ولا التاغ')),
        ),
        StreamBuilder(
          stream: stream,
          builder: (context, snap) {
            if (snap.hasError) return Text('${snap.error}');
            final docs = (snap.data?.docs ?? [])
                .where((d) =>
                    !(d['members'] as List).contains(uid) &&
                    (widget.goal == null ||
                        (d.data()['goals'] as List? ?? []).contains(widget.goal)) &&
                    '${d['name']} ${d['tag']}'.toLowerCase().contains(widget.query ?? search))
                .toList()
              ..sort((a, b) =>
                  Perks.rank('${b['leaderId']}').compareTo(Perks.rank('${a['leaderId']}')));
            if (docs.isEmpty) {
              return const Padding(
                  padding: EdgeInsets.all(24), child: Text('ما كاين حتى سكواد دابا'));
            }
            return Column(children: [
              for (final d in docs)
                SquadCard(
                  key: ValueKey(d.id),
                  squad: d.data(),
                  onLeader: () => openPlayer(context, '${d['leaderId']}', '${widget.me['name']}'),
                  action: d.data()['closed'] == true
                      ? const Text('التسجيل مسدود دابا',
                          textAlign: TextAlign.center, style: TextStyle(color: muted))
                      : JoinButton(squadId: d.id, me: widget.me),
                ),
            ]);
          },
        ),
      ]);
}

class JoinButton extends StatefulWidget {
  final String squadId;
  final Map<String, dynamic> me;
  const JoinButton({super.key, required this.squadId, required this.me});
  @override
  State<JoinButton> createState() => _JoinButtonState();
}

class _JoinButtonState extends State<JoinButton> {
  late final request = db.doc('squads/${widget.squadId}/requests/$uid');
  late final stream = request.snapshots();

  Future<void> send() => guard(context, () async {
        final mine =
            await db.collection('squads').where('members', arrayContains: uid).limit(1).get();
        if (mine.docs.isNotEmpty) {
          if (mounted) toast(context, 'راك ديجا فسكواد، خرج منو أولاً');
          return;
        }
        final profile = await db.doc('users/$uid').get();
        await request.set({
          'name': profile.data()?['name'] ?? widget.me['name'],
          'role': profile.data()?['role'] ?? '—',
          'at': FieldValue.serverTimestamp(),
        });
      });

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: stream,
        builder: (context, snap) => snap.data?.exists == true
            ? OutlinedButton(
                onPressed: () => guard(context, () => request.delete()),
                child: const Text('تصيفط الطلب · ضغط باش تلغيه'))
            : GradientButton(label: 'طلب انضمام', icon: 'join', onPressed: send),
      );
}

/// القائد كيصيفط دعوة للاعب
Future<void> invite(BuildContext context, Squad squad, String id, String name) =>
    guard(context, () async {
      if ((squad['members'] as List).contains(id)) {
        toast(context, 'راه ديجا فالسكواد');
        return;
      }
      final ref = db.doc('invites/${squad.id}_$id');
      final sent = await db
          .collection('invites')
          .where('squadId', isEqualTo: squad.id)
          .where('from', isEqualTo: uid)
          .get();
      if (sent.docs.any((d) => d.id == ref.id)) {
        if (context.mounted) toast(context, 'ديجا صيفطتي ليه دعوة');
        return;
      }
      await ref.set({
        'squadId': squad.id,
        'from': uid,
        'to': id,
        'toName': name,
        'at': FieldValue.serverTimestamp(),
      });
      if (context.mounted) toast(context, 'تصيفطات الدعوة');
    });

/// زر "دعوة" فبروفايل لاعب، كيبان غير للقائد
class InviteButton extends StatefulWidget {
  final String id;
  final String name;
  const InviteButton({super.key, required this.id, required this.name});
  @override
  State<InviteButton> createState() => _InviteButtonState();
}

class _InviteButtonState extends State<InviteButton> {
  final stream = db.collection('squads').where('leaderId', isEqualTo: uid).limit(1).snapshots();

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: stream,
        builder: (context, snap) {
          final docs = snap.data?.docs ?? [];
          if (docs.isEmpty || (docs.first['members'] as List).contains(widget.id)) {
            return const SizedBox();
          }
          return GradientButton(
              label: 'دعوة للسكواد',
              icon: 'join',
              onPressed: () => invite(context, docs.first, widget.id, widget.name));
        },
      );
}

/// الدعوات اللي وصلوني
class InvitesInbox extends StatefulWidget {
  const InvitesInbox({super.key});
  @override
  State<InvitesInbox> createState() => _InvitesInboxState();
}

class _InvitesInboxState extends State<InvitesInbox> {
  final stream = db.collection('invites').where('to', isEqualTo: uid).snapshots();

  Future<void> accept(DocumentReference<Map<String, dynamic>> invite, String squadId) =>
      guard(context, () async {
        final mine =
            await db.collection('squads').where('members', arrayContains: uid).limit(1).get();
        if (mine.docs.isNotEmpty) {
          if (mounted) toast(context, 'راك ديجا فسكواد، خرج منو أولاً');
          return;
        }
        final profile = await db.doc('users/$uid').get();
        final name = '${profile.data()?['name']}';
        final squad = db.doc('squads/$squadId');
        final batch = db.batch();
        batch.update(squad, {
          'members': FieldValue.arrayUnion([uid]),
          'memberNames.$uid': name,
        });
        batch.delete(invite);
        await batch.commit();
        await squad
            .collection('log')
            .add({'text': 'دخل $name', 'at': FieldValue.serverTimestamp()});
      });

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: stream,
        builder: (context, snap) {
          final docs = snap.data?.docs ?? [];
          if (docs.isEmpty) return const SizedBox();
          return Column(children: [
            SectionTitle('join', 'دعوات وصلوك (${docs.length})'),
            for (final d in docs)
              FutureBuilder(
                key: ValueKey(d.id),
                future: db.doc('squads/${d['squadId']}').get(),
                builder: (context, squad) {
                  final data = squad.data?.data();
                  if (squad.connectionState != ConnectionState.done) return const SizedBox();
                  if (data == null) {
                    return TextButton(
                        onPressed: () => guard(context, () => d.reference.delete()),
                        child: const Text('دعوة من سكواد تمسح · حيدها'));
                  }
                  return SquadCard(
                    squad: data,
                    action: Row(children: [
                      Expanded(
                        child: GradientButton(
                            label: 'قبول',
                            icon: 'check',
                            onPressed: () => accept(d.reference, '${d['squadId']}')),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                          onPressed: () => guard(context, () => d.reference.delete()),
                          child: const Text('رفض')),
                    ]),
                  );
                },
              ),
          ]);
        },
      );
}

/// القائد كيقلب على لاعبين ويصيفط ليهم دعوة
class InvitePlayers extends StatefulWidget {
  final Squad squad;
  const InvitePlayers({super.key, required this.squad});
  @override
  State<InvitePlayers> createState() => _InvitePlayersState();
}

class _InvitePlayersState extends State<InvitePlayers> {
  final users = db.collection('users').limit(200).snapshots();
  late final sent = db
      .collection('invites')
      .where('squadId', isEqualTo: widget.squad.id)
      .where('from', isEqualTo: uid)
      .snapshots();
  String search = '';
  String? role;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: brandBar(),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
                onChanged: (v) => setState(() => search = v.trim().toLowerCase()),
                decoration: const InputDecoration(labelText: 'قلب بالسمية ولا ID')),
          ),
          Wrap(spacing: 8, children: [
            for (final r in roles)
              ChoiceChip(
                  label: Text(r),
                  selected: role == r,
                  onSelected: (on) => setState(() => role = on ? r : null)),
          ]),
          Expanded(
            child: StreamBuilder(
              stream: sent,
              builder: (context, invites) => StreamBuilder(
                stream: users,
                builder: (context, snap) {
                  if (snap.hasError) return Center(child: Text('${snap.error}'));
                  final invited = {...?invites.data?.docs.map((d) => '${d['to']}')};
                  final members = widget.squad['members'] as List;
                  final docs = (snap.data?.docs ?? [])
                      .where((d) =>
                          !members.contains(d.id) &&
                          (role == null || d.data()['role'] == role) &&
                          '${d.data()['name']} ${d.data()['gameId']}'
                              .toLowerCase()
                              .contains(search))
                      .toList();
                  return ListView.builder(
                    itemCount: docs.length,
                    itemBuilder: (context, i) {
                      final d = docs[i];
                      final p = d.data();
                      return PersonCard(
                        key: ValueKey(d.id),
                        id: d.id,
                        name: '${p['name']}',
                        subtitle: '${p['role']} · ${p['level']} · ${p['country']}',
                        onTap: () => openPlayer(context, d.id, '${widget.squad['memberNames'][uid]}'),
                        actions: [
                          invited.contains(d.id)
                              ? TextButton(
                                  onPressed: () => guard(
                                      context,
                                      () => db
                                          .doc('invites/${widget.squad.id}_${d.id}')
                                          .delete()),
                                  child: const Text('إلغاء'))
                              : TextButton(
                                  onPressed: () =>
                                      invite(context, widget.squad, d.id, '${p['name']}'),
                                  child: const Text('دعوة')),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ]),
      );
}
