import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'avatar.dart';
import 'card.dart';
import 'data.dart';
import 'player.dart';
import 'support.dart';
import 'perks.dart';
import 'tournaments.dart';
import 'ui.dart';

/// تأكيد الإيميل وزر لوحة الأدمين فالبروفايل
class AccountTools extends StatefulWidget {
  const AccountTools({super.key});
  @override
  State<AccountTools> createState() => _AccountToolsState();
}

class _AccountToolsState extends State<AccountTools> {
  bool admin = false;

  @override
  void initState() {
    super.initState();
    check();
  }

  // القواعد هي اللي كتحدد شكون الأدمين: يلا نجحت القراءة راه هو
  Future<void> check() async {
    try {
      await db.doc('admin/access').get();
      if (mounted) setState(() => admin = true);
    } on FirebaseException catch (_) {
      if (mounted) setState(() => admin = false);
    }
  }

  Future<void> refresh() => guard(context, () async {
        await FirebaseAuth.instance.currentUser!.reload();
        final user = FirebaseAuth.instance.currentUser!;
        await user.getIdToken(true);
        await check();
        if (mounted) {
          setState(() {});
          toast(context, user.emailVerified ? 'الإيميل مأكد' : 'مازال ما تأكدش');
        }
      });

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser!;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (admin)
        GradientButton(
            label: 'لوحة الأدمين',
            icon: 'crown',
            onPressed: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => const AdminScreen()))),
      if (!user.emailVerified)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              const Text('الإيميل ديالك مازال ما تأكدش'),
              Wrap(spacing: 8, alignment: WrapAlignment.center, children: [
                TextButton(
                    onPressed: () => guard(context, () async {
                          await user.sendEmailVerification();
                          if (context.mounted) {
                            toast(context, 'صيفطنا ليك رابط، شوف حتى Spam');
                          }
                        }),
                    child: const Text('صيفط رابط التأكيد')),
                TextButton(onPressed: refresh, child: const Text('أكدت، حدّث')),
              ]),
            ]),
          ),
        ),
      const SizedBox(height: 8),
    ]);
  }
}

class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});
  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 6,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('لوحة الأدمين'),
            bottom: const TabBar(isScrollable: true, tabs: [
              Tab(text: 'عام'),
              Tab(text: 'الدعم'),
              Tab(text: 'البلاغات'),
              Tab(text: 'اللاعبين'),
              Tab(text: 'السكوادات'),
              Tab(text: 'الإعلانات'),
            ]),
          ),
          body: const TabBarView(children: [
            Overview(),
            Tickets(),
            Reports(),
            Players(),
            AdminSquads(),
            AdminPosts()
          ]),
        ),
      );
}

class Overview extends StatefulWidget {
  const Overview({super.key});
  @override
  State<Overview> createState() => _OverviewState();
}

class _OverviewState extends State<Overview> {
  final news = TextEditingController();
  final ad = TextEditingController();
  late Future<List<int>> counts = load();

  @override
  void initState() {
    super.initState();
    db.doc('config/announcement').get().then((d) {
      if (mounted) news.text = d.data()?['text'] as String? ?? '';
    }).ignore();
  }

  @override
  void dispose() {
    news.dispose();
    ad.dispose();
    super.dispose();
  }

  Future<void> publishAd(String text) => guard(context, () async {
        await db.doc('config/ad').set({'text': text, 'at': FieldValue.serverTimestamp()});
        if (mounted) toast(context, text.isEmpty ? 'تحيد الإعلان' : 'تنشر الإعلان');
      });

  Future<List<int>> load() async {
    Future<int> count(Query query) async => (await query.count().get()).count ?? 0;
    return Future.wait([
      count(db.collection('users')),
      count(db.collection('squads')),
      count(db.collection('posts')),
      count(db.collection('tickets').where('status', isEqualTo: 'open')),
      count(db.collection('reports')),
      count(db.collection('banned')),
    ]);
  }

  Future<void> publish(String text) => guard(context, () async {
        await db
            .doc('config/announcement')
            .set({'text': text, 'at': FieldValue.serverTimestamp()});
        if (mounted) toast(context, text.isEmpty ? 'تحيد الإعلان' : 'تنشر الإعلان');
      });

  @override
  Widget build(BuildContext context) {
    const labels = ['اللاعبين', 'السكوادات', 'الإعلانات', 'دعم مفتوح', 'البلاغات', 'المحظورين'];
    return ListView(padding: const EdgeInsets.all(12), children: [
      FutureBuilder(
        future: counts,
        builder: (context, snap) {
          if (snap.hasError) return Text('${snap.error}');
          return GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (var i = 0; i < labels.length; i++)
                Card(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text('${snap.data?[i] ?? '…'}',
                        style: const TextStyle(
                            fontSize: 28, fontWeight: FontWeight.w900, color: cyan)),
                    Text(labels[i], style: const TextStyle(color: muted, fontSize: 12)),
                  ]),
                ),
            ],
          );
        },
      ),
      TextButton(onPressed: () => setState(() => counts = load()), child: const Text('تحديث')),
      OutlinedButton.icon(
          icon: const AppIcon('send', size: 20),
          label: const Text('حسابات التواصل (Instagram...)'),
          onPressed: () => editLinks(context)),
      const SizedBox(height: 8),
      OutlinedButton.icon(
          icon: const AppIcon('trophy', size: 20),
          label: const Text('تسيير البطولات'),
          onPressed: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const TournamentsScreen(admin: true)))),
      const SizedBox(height: 12),
      TextField(
          controller: news,
          maxLength: 200,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'إعلان للجميع (كيبان فالرئيسية)')),
      GradientButton(label: 'نشر', icon: 'send', onPressed: () => publish(news.text.trim())),
      TextButton(
          onPressed: () {
            news.clear();
            publish('');
          },
          child: const Text('حيد الإعلان')),
      TextField(
          controller: ad,
          maxLength: 200,
          maxLines: 2,
          decoration:
              const InputDecoration(labelText: 'إعلان تجاري (كيبان غير للخطة المجانية)')),
      GradientButton(label: 'نشر', icon: 'send', onPressed: () => publishAd(ad.text.trim())),
      TextButton(
          onPressed: () {
            ad.clear();
            publishAd('');
          },
          child: const Text('حيد الإعلان التجاري')),
    ]);
  }
}

class Tickets extends StatefulWidget {
  const Tickets({super.key});
  @override
  State<Tickets> createState() => _TicketsState();
}

class _TicketsState extends State<Tickets> {
  final stream =
      db.collection('tickets').orderBy('lastAt', descending: true).limit(100).snapshots();
  String? status = 'open';

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: Wrap(spacing: 8, children: [
            for (final entry in {null: 'الكل', ...ticketStatus}.entries)
              ChoiceChip(
                  label: Text(entry.value),
                  selected: status == entry.key,
                  onSelected: (_) => setState(() => status = entry.key)),
          ]),
        ),
        Expanded(
          child: StreamBuilder(
            stream: stream,
            builder: (context, snap) {
              if (snap.hasError) return Center(child: Text('${snap.error}'));
              final docs = (snap.data?.docs ?? [])
                  .where((d) =>
                      d.data()['lastText'] != '' &&
                      (status == null || d.data()['status'] == status))
                  .toList();
              // أصحاب الخطط عندهم الأولوية
              docs.sort((a, b) =>
                  Perks.rank('${b['from']}').compareTo(Perks.rank('${a['from']}')));
              if (docs.isEmpty) return const Center(child: Text('ما كاين والو'));
              return ListView(padding: const EdgeInsets.all(8), children: [
                for (final d in docs) TicketTile(ticket: d, admin: true),
              ]);
            },
          ),
        ),
      ]);
}

Future<void> setBan(BuildContext context, String id, bool ban) => guard(context, () async {
      if (id == uid) {
        toast(context, 'ما يمكنش تحظر راسك');
        return;
      }
      if (ban) {
        await db.doc('banned/$id').set({'at': FieldValue.serverTimestamp()});
        await db.doc('posts/$id').delete();
      } else {
        await db.doc('banned/$id').delete();
      }
      if (context.mounted) toast(context, ban ? 'تحظر' : 'تحيد الحظر');
    });

class Reports extends StatefulWidget {
  const Reports({super.key});
  @override
  State<Reports> createState() => _ReportsState();
}

class _ReportsState extends State<Reports> {
  final stream =
      db.collection('reports').orderBy('at', descending: true).limit(100).snapshots();

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: stream,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('${snap.error}'));
          final docs = snap.data?.docs ?? [];
          if (docs.isEmpty) return const Center(child: Text('ما كاين حتى بلاغ'));
          return ListView(padding: const EdgeInsets.all(8), children: [
            for (final d in docs) card(d),
          ]);
        },
      );

  Widget card(QueryDocumentSnapshot<Map<String, dynamic>> d) {
    final r = d.data();
    final target = '${r['target']}';
    // البلاغات القديمة ما فيهاش about
    final about = r['about'] as String? ??
        (target.startsWith('user/') || target.startsWith('post/') ? target.split('/')[1] : null);
    final kind = target.startsWith('user/')
        ? 'بلاغ على لاعب'
        : target.startsWith('post/')
            ? 'بلاغ على إعلان'
            : target == 'support'
                ? 'رسالة دعم قديمة'
                : 'بلاغ على رسالة';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$kind · ${ticketTime(r['at'])}',
              style: const TextStyle(color: muted, fontSize: 12)),
          Text('${r['reason']}', style: const TextStyle(fontWeight: FontWeight.w800)),
          if (r['text'] != null) Text('«${r['text']}»'),
          Wrap(spacing: 4, children: [
            if (about != null) ...[
              TextButton(
                  onPressed: () => openPlayer(context, about, 'الأدمين'),
                  child: const Text('شوف اللاعب')),
              TextButton(
                  onPressed: () => setBan(context, about, true), child: const Text('حظر')),
              if (target.startsWith('post/'))
                TextButton(
                    onPressed: () => guard(context, () => db.doc('posts/$about').delete()),
                    child: const Text('مسح الإعلان')),
            ],
            TextButton(
                onPressed: () => guard(context, () => d.reference.delete()),
                child: const Text('تعالج')),
          ]),
        ]),
      ),
    );
  }
}

class Players extends StatefulWidget {
  const Players({super.key});
  @override
  State<Players> createState() => _PlayersState();
}

class _PlayersState extends State<Players> {
  final users = db.collection('users').limit(500).snapshots();
  final banned = db.collection('banned').snapshots();
  String search = '';

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: TextField(
              onChanged: (v) => setState(() => search = v.trim().toLowerCase()),
              decoration: const InputDecoration(labelText: 'قلب بالسمية ولا ID')),
        ),
        Expanded(
          child: StreamBuilder(
            stream: banned,
            builder: (context, bans) => StreamBuilder(
              stream: users,
              builder: (context, snap) {
                if (snap.hasError) return Center(child: Text('${snap.error}'));
                final ids = {...?bans.data?.docs.map((d) => d.id)};
                final docs = (snap.data?.docs ?? [])
                    .where((d) => '${d.data()['name']} ${d.data()['gameId']}'
                        .toLowerCase()
                        .contains(search))
                    .toList();
                return ListView.builder(
                  itemCount: docs.length,
                  itemBuilder: (context, i) {
                    final d = docs[i];
                    final p = d.data();
                    final isBanned = ids.contains(d.id);
                    return ListTile(
                      leading: Avatar(id: d.id, name: '${p['name']}', photo: p['photo'] as String?),
                      title: PlanName(d.id, '${p['name']}'),
                      subtitle: Text('ID: ${p['gameId']} · ${p['country'] ?? ''}'),
                      trailing: PopupMenuButton<String>(
                        icon: isBanned ? const AppIcon('block') : const Icon(Icons.more_vert),
                        onSelected: (action) {
                          if (action == 'plan') {
                            grantPlan(context, d.id, '${p['name']}');
                          } else if (action == 'message') {
                            openSupportChat(context, player: d.id, name: '${p['name']}');
                          } else if (action == 'photo') {
                            guard(context,
                                () => d.reference.update({'photo': FieldValue.delete()}));
                          } else {
                            setBan(context, d.id, !isBanned);
                          }
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(value: 'plan', child: Text('عطيه خطة')),
                          const PopupMenuItem(value: 'message', child: Text('راسلو من الدعم')),
                          const PopupMenuItem(value: 'photo', child: Text('حيد التصويرة')),
                          PopupMenuItem(
                              value: 'ban', child: Text(isBanned ? 'حيد الحظر' : 'حظر')),
                        ],
                      ),
                      onTap: () => openPlayer(context, d.id, 'الأدمين'),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ]);
}

Future<bool> confirmDelete(BuildContext context, String what) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text('تمسح $what؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('لا')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('آه')),
        ],
      ),
    ) ??
    false;

class AdminSquads extends StatefulWidget {
  const AdminSquads({super.key});
  @override
  State<AdminSquads> createState() => _AdminSquadsState();
}

class _AdminSquadsState extends State<AdminSquads> {
  final stream = db.collection('squads').limit(200).snapshots();

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: stream,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('${snap.error}'));
          return ListView(padding: const EdgeInsets.all(8), children: [
            for (final d in snap.data?.docs ?? [])
              Card(
                child: ListTile(
                  leading: Avatar(name: '${d['name']}', photo: d.data()['logo'] as String?),
                  title: Text('[${d['tag']}] ${d['name']}'),
                  subtitle: Text('${(d['members'] as List).length} لاعبين'),
                  onTap: () => openPlayer(context, '${d['leaderId']}', 'الأدمين'),
                  trailing: IconButton(
                      icon: const AppIcon('delete'),
                      onPressed: () async {
                        if (!await confirmDelete(context, 'السكواد') || !context.mounted) return;
                        await guard(context, () async {
                          await db.doc('posts/${d['leaderId']}').delete();
                          await d.reference.delete();
                        });
                      }),
                ),
              ),
          ]);
        },
      );
}

class AdminPosts extends StatefulWidget {
  const AdminPosts({super.key});
  @override
  State<AdminPosts> createState() => _AdminPostsState();
}

class _AdminPostsState extends State<AdminPosts> {
  final stream =
      db.collection('posts').orderBy('createdAt', descending: true).limit(100).snapshots();

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: stream,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('${snap.error}'));
          return ListView(children: [
            for (final d in snap.data?.docs ?? [])
              PostCard(
                    owner: d.id,
                post: d.data(),
                onProfile: () => openPlayer(context, d.id, 'الأدمين'),
                actionLabel: 'مسح الإعلان',
                actionIcon: 'delete',
                onAction: () async {
                  if (!await confirmDelete(context, 'الإعلان') || !context.mounted) return;
                  await guard(context, () => d.reference.delete());
                },
              ),
          ]);
        },
      );
}

Future<void> editLinks(BuildContext context) => guard(context, () async {
      final ref = db.doc('config/links');
      final old = (await ref.get()).data() ?? {};
      if (!context.mounted) return;
      final fields = {
        for (final k in ['instagram', 'tiktok', 'whatsapp', 'email'])
          k: TextEditingController(text: '${old[k] ?? ''}')
      };
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('حسابات التواصل'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final f in fields.entries)
                TextField(
                    controller: f.value,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(labelText: f.key)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('حفظ')),
          ],
        ),
      );
      if (ok != true) return;
      await ref.set({for (final f in fields.entries) f.key: f.value.text.trim()});
      if (context.mounted) toast(context, 'تسجلو');
    });
