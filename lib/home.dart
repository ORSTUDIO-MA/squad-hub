import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'avatar.dart';
import 'card.dart';
import 'data.dart';
import 'menu.dart';
import 'notify.dart';
import 'perks.dart';
import 'player.dart';
import 'posts.dart';
import 'social.dart';
import 'squad.dart';
import 'support.dart';
import 'tournaments.dart';
import 'ui.dart';

class HomeScreen extends StatefulWidget {
  final Map<String, dynamic> me;
  final ValueChanged<int> go;
  const HomeScreen({super.key, required this.me, required this.go});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final squadStream =
      db.collection('squads').where('members', arrayContains: uid).limit(1).snapshots();
  final postStream =
      db.collection('posts').orderBy('createdAt', descending: true).limit(10).snapshots();
  final newsStream = db.doc('config/announcement').snapshots();
  final tourStream =
      db.collection('tournaments').orderBy('at', descending: true).limit(8).snapshots();

  void push(Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  void openAds() => push(Scaffold(appBar: brandBar(), body: PostsScreen(me: widget.me)));

  Widget header() {
    final hour = DateTime.now().hour;
    final hello = hour < 12 ? 'صباح الخير' : (hour < 18 ? 'نهارك مبروك' : 'مسا الخير');
    final name = '${widget.me['name']}';
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      padding: const EdgeInsets.all(16),
      decoration: heroBox(),
      child: InkWell(
        onTap: () => widget.go(4),
        child: Row(children: [
          Avatar(
              id: uid,
              frame: widget.me['frame'] as String?,
              name: name,
              photo: widget.me['photo'] as String?,
              size: 62),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(hello, style: const TextStyle(color: cyan, fontSize: 13)),
              PlanName(uid, name,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
              Text('${widget.me['role']} · ${widget.me['level']}',
                  style: const TextStyle(color: muted, fontSize: 12)),
            ]),
          ),
          const Image(image: AssetImage('assets/logo.png'), width: 54, height: 54),
        ]),
      ),
    );
  }

  Widget action(String icon, String label, VoidCallback onTap) => Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Column(children: [
            IconTile(icon, size: 60),
            const SizedBox(height: 6),
            Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
          ]),
        ),
      );

  Widget title(String icon, String text, [Widget? trailing]) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
        child: Row(children: [
          AppIcon(icon),
          const SizedBox(width: 8),
          Text(text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const Spacer(),
          if (trailing != null) trailing,
        ]),
      );

  Widget squadSection() => StreamBuilder(
        stream: squadStream,
        builder: (context, snap) {
          final docs = snap.data?.docs ?? [];
          final squad = docs.isEmpty ? null : docs.first;
          return Column(children: [
            title('squad', 'السكواد ديالي'),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 12),
              decoration: cardBox(purple),
              child: ListTile(
                contentPadding: const EdgeInsets.all(12),
                leading: squad == null
                    ? const IconTile('create', size: 52)
                    : Avatar(
                        name: '${squad['name']}',
                        photo: squad.data()['logo'] as String?,
                        size: 52),
                title: Text(squad == null ? 'مازال ما عندكش سكواد' : '${squad['name']}',
                    style: const TextStyle(fontWeight: FontWeight.w900)),
                subtitle: Text(
                    squad == null
                        ? 'فتح واحد ولا انضم لشي سكواد'
                        : '[${squad['tag']}] · ${(squad['members'] as List).length} لاعبين',
                    style: const TextStyle(color: muted)),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                onTap: () => widget.go(2),
              ),
            ),
            if (squad != null)
              NextEvent(
                  key: ValueKey(squad.id),
                  squadRef: squad.reference,
                  onTap: () => widget.go(2)),
          ]);
        },
      );

  Widget tournaments() => StreamBuilder(
        stream: tourStream,
        builder: (context, snap) {
          final docs =
              (snap.data?.docs ?? []).where((d) => d.data()['status'] != 'done').toList();
          if (docs.isEmpty) return const SizedBox();
          return Column(children: [
            title('trophy', 'البطولات'),
            SizedBox(
              height: 118,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                children: [
                  for (final d in docs)
                    GestureDetector(
                      onTap: () => push(
                          TournamentScreen(tournament: d.reference, admin: false)),
                      child: Container(
                        width: 230,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        padding: const EdgeInsets.all(12),
                        decoration: heroBox(),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(field(d.data(), 'title'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w900)),
                          const SizedBox(height: 6),
                          Text(
                              '${field(d.data(), 'mode')} · '
                              '${when((d['at'] as Timestamp).toDate())}',
                              style: const TextStyle(color: cyan, fontSize: 12)),
                          const Spacer(),
                          StatusPill(field(d.data(), 'status')),
                        ]),
                      ),
                    ),
                ],
              ),
            ),
          ]);
        },
      );

  Widget friends() {
    final ids = List<String>.from(widget.me['friends'] as List? ?? []).take(12).toList();
    if (ids.isEmpty) return const SizedBox();
    return Column(children: [
      title('players', 'الأصدقاء',
          TextButton(onPressed: () => push(const FriendsScreen()), child: const Text('الكل'))),
      SizedBox(
        height: 92,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          children: [for (final id in ids) FriendBubble(key: ValueKey(id), id: id)],
        ),
      ),
    ]);
  }

  Widget ads() => StreamBuilder(
        stream: postStream,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('${snap.error}'));
          final now = Timestamp.now();
          final blocked = List<String>.from(widget.me['blocked'] as List? ?? []);
          final docs = (snap.data?.docs ?? [])
              .where((d) =>
                  (d['expiresAt'] as Timestamp).compareTo(now) > 0 && !blocked.contains(d.id))
              .take(3)
              .toList();
          if (docs.isEmpty) return const Center(child: Text('ما كاين حتى إعلان دابا'));
          return Column(children: [
            for (final d in docs)
              PostCard(
                owner: d.id,
                post: d.data(),
                onProfile: () => openPlayer(context, d.id, '${widget.me['name']}'),
                actionLabel: 'التفاصيل',
                actionIcon: 'search',
                onAction: openAds,
              ),
          ]);
        },
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        drawer: const AppMenu(),
        appBar: brandBar(
          actions: [NotifyBell(go: widget.go)],
          leading: Builder(
            builder: (context) => IconButton(
                tooltip: 'القائمة',
                onPressed: () => Scaffold.of(context).openDrawer(),
                icon: const SupportBadge(child: Icon(Icons.menu, size: 30, color: cyan))),
          ),
        ),
        body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
          header(),
          StreamBuilder(
            stream: newsStream,
            builder: (context, snap) {
              final text = snap.data?.data()?['text'] as String? ?? '';
              if (text.isEmpty) return const SizedBox();
              return Container(
                margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                decoration: cardBox(cyan),
                child: ListTile(leading: const AppIcon('fire', size: 30), title: Text(text)),
              );
            },
          ),
          const SponsorCard(),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 16, 8, 0),
            child: Row(children: [
              action('search', 'قلب', () => widget.go(1)),
              action('create', 'إعلان', openAds),
              action('trophy', 'البطولات', () => push(const TournamentsScreen())),
              action('chat', 'الدردشة', () => widget.go(3)),
            ]),
          ),
          squadSection(),
          tournaments(),
          friends(),
          title('fire', 'إعلانات جديدة',
              TextButton(onPressed: openAds, child: const Text('الكل · نشر إعلان'))),
          ads(),
        ]),
      );
}

class FriendBubble extends StatefulWidget {
  final String id;
  const FriendBubble({super.key, required this.id});
  @override
  State<FriendBubble> createState() => _FriendBubbleState();
}

class _FriendBubbleState extends State<FriendBubble> {
  late final stream = db.doc('users/${widget.id}').snapshots();

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: stream,
        builder: (context, snap) {
          final p = snap.data?.data();
          if (p == null) return const SizedBox();
          final name = '${p['name']}';
          return GestureDetector(
            onTap: () => openPlayer(context, widget.id, ''),
            child: SizedBox(
              width: 76,
              child: Column(children: [
                Stack(alignment: Alignment.bottomLeft, children: [
                  Avatar(
                      id: widget.id,
                      frame: p['frame'] as String?,
                      name: name,
                      photo: p['photo'] as String?,
                      size: 58),
                  if (isOnline(p['lastSeen']))
                    const Icon(Icons.circle, size: 16, color: Color(0xFF3DFF8B)),
                ]),
                const SizedBox(height: 4),
                Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12)),
              ]),
            ),
          );
        },
      );
}
