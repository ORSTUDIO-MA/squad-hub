import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'board.dart';
import 'card.dart';
import 'chat.dart';
import 'avatar.dart';
import 'data.dart';
import 'pick.dart';
import 'player.dart';
import 'squads_hub.dart';
import 'social.dart';
import 'identity.dart';
import 'perks.dart';
import 'ranking.dart';
import 'tournaments.dart';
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
            appBar: brandBar(),
            body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
              const InvitesInbox(),
              Card(
                margin: const EdgeInsets.all(12),
                child: ExpansionTile(
                  leading: const AppIcon('create', size: 30),
                  title: const Text('فتح سكواد ديالك'),
                  childrenPadding: const EdgeInsets.all(16),
                  children: [
                    TextField(
                        controller: name,
                        maxLength: 30,
                        decoration: const InputDecoration(labelText: 'سمية السكواد')),
                    TextField(
                        controller: tag,
                        maxLength: 5,
                        decoration: const InputDecoration(labelText: 'التاغ')),
                    GradientButton(label: 'فتح السكواد', icon: 'create', onPressed: create),
                  ],
                ),
              ),
              SquadDirectory(me: widget.me),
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
      guard(context, () async {
        final other =
            await db.collection('squads').where('members', arrayContains: r.id).limit(1).get();
        if (other.docs.isNotEmpty) {
          await r.reference.delete();
          if (context.mounted) toast(context, 'هاد اللاعب دخل لسكواد آخر');
          return;
        }
        final batch = db.batch();
        batch.update(squad.reference, {
          'members': FieldValue.arrayUnion([r.id]),
          'memberNames.${r.id}': r['name'],
        });
        batch.delete(r.reference);
        log(batch, 'دخل ${r['name']}');
        await batch.commit();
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

  void push(BuildContext context, Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  Future<void> editText(BuildContext context, String field, String title) async {
    final input = TextEditingController(text: squad.data()?[field] as String? ?? '');
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(controller: input, maxLength: 150, maxLines: 3),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, input.text.trim()),
              child: const Text('حفظ')),
        ],
      ),
    );
    if (value == null || !context.mounted) return;
    await guard(context, () => squad.reference.update({field: value}));
  }

  Future<void> changeLogo(BuildContext context) async {
    final photo = await pickSmallPhoto(context);
    if (photo == null || !context.mounted) return;
    await guard(context, () => squad.reference.update({'logo': photo}));
  }

  Future<void> leave(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(isLeader ? 'تمسح السكواد؟' : 'تخرج من السكواد؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('لا')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('آه')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    if (!isLeader) return remove(context, uid);
    // نمسحو حتى الإعلان ديال السكواد
    await guard(context, () async {
      await db.doc('posts/$uid').delete();
      await squad.reference.delete();
    });
  }

  Widget hero(BuildContext context) {
    final data = squad.data()!;
    final goals = List<String>.from(data['goals'] as List? ?? []);
    final bio = data['bio'] as String? ?? '';
    final leader = '${data['leaderId']}';
    return Container(
      margin: const EdgeInsets.all(12),
      clipBehavior: Clip.antiAlias,
      decoration: cardBox(purple),
      child: Column(children: [
        Cover(
          gradient: bannerGradient(leader, data['banner']),
          avatar: GestureDetector(
            onTap: isLeader ? () => changeLogo(context) : null,
            child: Stack(alignment: Alignment.bottomRight, children: [
              Avatar(name: '${data['name']}', photo: data['logo'] as String?, size: 112),
              if (isLeader)
                const CircleAvatar(
                    radius: 16, backgroundColor: purple, child: AppIcon('image', size: 20)),
            ]),
          ),
        ),
        const SizedBox(height: 10),
        Text('${data['name']}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
        Text('[${data['tag']}] · $gameName', style: const TextStyle(color: cyan)),
        if (bio.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(bio, textAlign: TextAlign.center, style: const TextStyle(height: 1.5)),
          ),
        if (isLeader)
          TextButton(
              onPressed: () => editText(context, 'bio', 'وصف السكواد'),
              child: Text(bio.isEmpty ? 'زيد وصف للسكواد' : 'بدل الوصف')),
        const SizedBox(height: 4),
        Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
          for (final g in squadGoals)
            if (isLeader)
              FilterChip(
                label: Text(g),
                selected: goals.contains(g),
                onSelected: (on) => guard(
                    context,
                    () => squad.reference.update({
                          'goals':
                              on ? FieldValue.arrayUnion([g]) : FieldValue.arrayRemove([g])
                        })),
              )
            else if (goals.contains(g))
              Chip(label: Text(g)),
        ]),
        if (isLeader && Perks.rank(uid) >= 2)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Swatches(
                colors: banners,
                selected: data['banner'] ?? 'brand',
                onPick: (k) => guard(context, () => squad.reference.update({'banner': k}))),
          ),
        const SizedBox(height: 14),
      ]),
    );
  }

  Widget news(BuildContext context) {
    final text = squad.data()?['news'] as String? ?? '';
    if (text.isEmpty && !isLeader) return const SizedBox();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: cardBox(cyan),
      child: ListTile(
        leading: const AppIcon('fire', size: 30),
        title: const Text('إعلان القائد', style: TextStyle(color: muted, fontSize: 12)),
        subtitle: Text(text.isEmpty ? 'ضغط باش تكتب إعلان للأعضاء' : text,
            style: const TextStyle(color: Colors.white, fontSize: 15)),
        onTap: isLeader ? () => editText(context, 'news', 'إعلان للأعضاء') : null,
      ),
    );
  }

  Widget tile(String icon, String label, VoidCallback onTap) => Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Ink(
            decoration: cardBox(purple),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconTile(icon, size: 48),
              const SizedBox(height: 6),
              Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
            ]),
          ),
        ),
      );

  Widget stat(String icon, String value, String label) => Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: cardBox(),
          child: Column(children: [
            AppIcon(icon, size: 26),
            Text(value,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: cyan)),
            Text(label, style: const TextStyle(color: muted, fontSize: 11)),
          ]),
        ),
      );

  Widget stats() {
    final created = squad.data()?['createdAt'] as Timestamp?;
    final days = created == null ? 0 : DateTime.now().difference(created.toDate()).inDays;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(children: [
        stat('players', '${(squad['members'] as List).length}', 'لاعبين'),
        stat('calendar', '$days', 'يوم'),
        stat('tactics', '${(squad.data()?['goals'] as List? ?? []).length}', 'أهداف'),
      ]),
    );
  }

  Widget rulesCard(BuildContext context) {
    final text = squad.data()?['rules'] as String? ?? '';
    if (text.isEmpty && !isLeader) return const SizedBox();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: cardBox(),
      child: ListTile(
        leading: const AppIcon('rules', size: 30),
        title: const Text('قوانين السكواد', style: TextStyle(fontWeight: FontWeight.w900)),
        subtitle: Text(text.isEmpty ? 'ضغط باش تكتب القوانين' : text,
            style: const TextStyle(height: 1.6)),
        onTap: isLeader ? () => editText(context, 'rules', 'قوانين السكواد') : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final members = List<String>.from(squad['members'] as List);
    final names = squad['memberNames'] as Map;
    final myName = '${names[uid]}';

    final home = ListView(padding: const EdgeInsets.only(bottom: 32), children: [
      hero(context),
      stats(),
      const SizedBox(height: 8),
      news(context),
      NextEvent(
          squadRef: squad.reference,
          onTap: () =>
              push(context, ScheduleScreen(squadRef: squad.reference, leader: isLeader))),
      Padding(
        padding: const EdgeInsets.all(12),
        child: GridView.count(
          crossAxisCount: 2,
          childAspectRatio: 1.6,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            tile(
                'chat',
                'الدردشة',
                () => push(context,
                    ChatScreen(squadRef: squad.reference, name: myName, canPin: isLeader))),
            tile('tactics', 'لوحة الخطط',
                () => push(context, BoardScreen(squadRef: squad.reference))),
            tile(
                'calendar',
                'الجدول',
                () => push(
                    context, ScheduleScreen(squadRef: squad.reference, leader: isLeader))),
            tile('trophy', 'البطولات', () => push(context, const TournamentsScreen())),
          ],
        ),
      ),
      rulesCard(context),
    ]);

    final people = ListView(padding: const EdgeInsets.only(bottom: 32), children: [
      if (isLeader) ...[
        SwitchListTile(
            value: squad.data()?['closed'] != true,
            title: const Text('السكواد كيقبل أعضاء جداد'),
            onChanged: (open) =>
                guard(context, () => squad.reference.update({'closed': !open}))),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: GradientButton(
              label: 'دعوة لاعبين',
              icon: 'players',
              onPressed: () => push(context, InvitePlayers(squad: squad))),
        ),
        StreamBuilder(
          stream: squad.reference.collection('requests').snapshots(),
          builder: (context, snap) {
            final requests = snap.data?.docs ?? [];
            if (requests.isEmpty) return const SizedBox();
            return Column(children: [
              SectionTitle('join', 'طلبات الانضمام (${requests.length})'),
              for (final r in requests)
                PersonCard(
                  id: r.id,
                  name: '${r['name']}',
                  subtitle: '${r['role']}',
                  highlight: true,
                  onTap: () => openPlayer(context, r.id, myName),
                  actions: [
                    IconButton(
                        icon: const AppIcon('check', size: 30),
                        onPressed: () => accept(context, r)),
                    IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => guard(context, () => r.reference.delete())),
                  ],
                ),
            ]);
          },
        ),
      ],
      Roster(
        // كنعاودو التحميل غير يلا تبدلو الأعضاء
        key: ValueKey(members.join(',')),
        members: members,
        names: names,
        leaderId: '${squad['leaderId']}',
        myName: myName,
        onRemove: isLeader ? (m) => remove(context, m) : null,
      ),
    ]);

    final history = ListView(padding: const EdgeInsets.only(bottom: 32), children: [
      SquadTrophies(squadId: squad.id),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: OutlinedButton.icon(
            icon: const AppIcon('crown', size: 20),
            label: const Text('ترتيب السكوادات'),
            onPressed: () => push(context, const RankingScreen())),
      ),
      const SectionTitle('history', 'آخر النشاط'),
      StreamBuilder(
        stream: squad.reference
            .collection('log')
            .orderBy('at', descending: true)
            .limit(15)
            .snapshots(),
        builder: (context, snap) {
          final docs = snap.data?.docs ?? [];
          if (docs.isEmpty) {
            return const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: Text('مازال والو', style: TextStyle(color: muted)));
          }
          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 12),
            decoration: cardBox(),
            child: Column(children: [
              for (final d in docs)
                ListTile(
                    dense: true,
                    leading: const AppIcon('check', size: 18),
                    title: Text('${d['text']}')),
            ]),
          );
        },
      ),
      const SizedBox(height: 16),
      TextButton.icon(
        icon: const AppIcon('leave', size: 20),
        onPressed: () => leave(context),
        label: Text(isLeader ? 'مسح السكواد' : 'الخروج من السكواد'),
      ),
    ]);

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text('[${squad['tag']}] ${squad['name']}',
              style: const TextStyle(fontWeight: FontWeight.w900)),
          actions: [
            IconButton(
                tooltip: 'شارك السكواد',
                icon: const AppIcon('send'),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(
                      text: 'انضم لسكواد [${squad['tag']}] ${squad['name']} فـ $appName\n'
                          'https://orstudio-ma.github.io/squad-hub/'));
                  if (context.mounted) toast(context, 'تنسخ، لصقو فين ما بغيتي');
                }),
          ],
          bottom: const TabBar(tabs: [
            Tab(icon: AppIcon('home'), text: 'المقر'),
            Tab(icon: AppIcon('players'), text: 'الأعضاء'),
            Tab(icon: AppIcon('trophy'), text: 'الإنجازات'),
          ]),
        ),
        body: TabBarView(children: [home, people, history]),
      ),
    );
  }
}

/// أقرب تدريب ولا ماتش
class NextEvent extends StatefulWidget {
  final DocumentReference<Map<String, dynamic>> squadRef;
  final VoidCallback onTap;
  const NextEvent({super.key, required this.squadRef, required this.onTap});
  @override
  State<NextEvent> createState() => _NextEventState();
}

class _NextEventState extends State<NextEvent> {
  late final stream = widget.squadRef.collection('events').orderBy('at').snapshots();

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: stream,
        builder: (context, snap) {
          final now = DateTime.now();
          final next = (snap.data?.docs ?? [])
              .where((e) => (e['at'] as Timestamp).toDate().isAfter(now))
              .toList();
          if (next.isEmpty) return const SizedBox();
          final at = (next.first['at'] as Timestamp).toDate();
          final left = at.difference(now);
          final wait = left.inDays >= 1
              ? 'من دابا ${left.inDays} أيام'
              : left.inHours >= 1
                  ? 'من دابا ${left.inHours} ساعة'
                  : 'من دابا ${left.inMinutes} دقيقة';
          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: cardBox(purple),
            child: ListTile(
              leading: const AppIcon('calendar', size: 34),
              title: Text('${next.first['title']}',
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text('${at.day}/${at.month} · $wait',
                  style: const TextStyle(color: muted)),
              onTap: widget.onTap,
            ),
          );
        },
      );
}

/// الأعضاء مع الرولات ديالهم
class Roster extends StatefulWidget {
  final List<String> members;
  final Map names;
  final String leaderId;
  final String myName;
  final ValueChanged<String>? onRemove;
  const Roster({
    super.key,
    required this.members,
    required this.names,
    required this.leaderId,
    required this.myName,
    this.onRemove,
  });
  @override
  State<Roster> createState() => _RosterState();
}

class _RosterState extends State<Roster> {
  late final profiles =
      Future.wait([for (final m in widget.members) db.doc('users/$m').get()]);

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: profiles,
        builder: (context, snap) {
          final data = {for (final d in snap.data ?? []) d.id: d.data()};
          return Column(children: [
            SectionTitle('squad', 'الأعضاء (${widget.members.length})'),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                  '🟢 ${data.values.where((p) => isOnline(p?['lastSeen'])).length} متصلين دابا',
                  style: const TextStyle(color: muted)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9),
              child: Row(children: [
                for (final role in roles)
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: cardBox(),
                      child: Column(children: [
                        AppIcon(PostCard.roleIcons[role]!, size: 24),
                        Text('${data.values.where((p) => p?['role'] == role).length}',
                            style: const TextStyle(
                                fontSize: 20, fontWeight: FontWeight.w900, color: cyan)),
                        Text(role, style: const TextStyle(color: muted, fontSize: 11)),
                      ]),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 6),
            for (final m in widget.members)
              PersonCard(
                key: ValueKey(m),
                id: m,
                name: '${widget.names[m]}',
                subtitle: [
                  if (m == widget.leaderId) '👑 القائد',
                  if (data[m] != null) '${data[m]['role']} · ${data[m]['level']}',
                  if (data[m]?['mic'] == false) 'بلا ميكرو',
                  if (isOnline(data[m]?['lastSeen'])) '🟢 متصل',
                ].join(' · '),
                highlight: m == widget.leaderId,
                onTap: () => openPlayer(context, m, widget.myName),
                actions: [
                  if (widget.onRemove != null && m != uid)
                    IconButton(
                        icon: const AppIcon('block'), onPressed: () => widget.onRemove!(m)),
                ],
              ),
          ]);
        },
      );
}
