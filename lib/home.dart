import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'card.dart';
import 'data.dart';
import 'player.dart';
import 'posts.dart';
import 'support.dart';
import 'perks.dart';
import 'tournaments.dart';
import 'menu.dart';
import 'notify.dart';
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

  void openAds() => Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => Scaffold(appBar: brandBar(), body: PostsScreen(me: widget.me))));

  Widget squadCard(Map<String, dynamic>? squad) => Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF2A0F6B), Color(0xFF0B2A63)]),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: purple),
        ),
        child: Row(children: [
          const AppIcon('squad', size: 48),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(squad == null ? 'مازال ما عندكش سكواد' : '${squad['name']}',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              Text(
                  squad == null
                      ? 'فتح واحد ولا انضم لشي سكواد'
                      : '[${squad['tag']}] · ${(squad['members'] as List).length} لاعبين',
                  style: const TextStyle(color: muted)),
            ]),
          ),
          IconButton(
              onPressed: () => widget.go(2), icon: const Icon(Icons.arrow_forward_ios, size: 18)),
        ]),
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
        body: ListView(padding: const EdgeInsets.only(bottom: 20), children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text('أهلاً ${widget.me['name']} 👋',
                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text('جاهز للعب اليوم؟', style: TextStyle(color: muted)),
          ),
          StreamBuilder(
            stream: newsStream,
            builder: (context, snap) {
              final text = snap.data?.data()?['text'] as String? ?? '';
              if (text.isEmpty) return const SizedBox();
              return Card(
                margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                child: ListTile(leading: const AppIcon('fire', size: 30), title: Text(text)),
              );
            },
          ),
          const SponsorCard(),
          Container(
            margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            decoration: heroBox(),
            child: ListTile(
              leading: const IconTile('trophy', size: 46),
              title: const Text('البطولات', style: TextStyle(fontWeight: FontWeight.w900)),
              subtitle: const Text('سجل السكواد ديالك ونافس', style: TextStyle(color: muted)),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => const TournamentsScreen())),
            ),
          ),
          StreamBuilder(
            stream: squadStream,
            builder: (context, snap) {
              final docs = snap.data?.docs ?? [];
              return squadCard(docs.isEmpty ? null : docs.first.data());
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              const AppIcon('fire'),
              const SizedBox(width: 8),
              const Text('إعلانات جديدة',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const Spacer(),
              TextButton(onPressed: openAds, child: const Text('الكل · نشر إعلان')),
            ]),
          ),
          StreamBuilder(
            stream: postStream,
            builder: (context, snap) {
              if (snap.hasError) return Center(child: Text('${snap.error}'));
              final now = Timestamp.now();
              final blocked = List<String>.from(widget.me['blocked'] as List? ?? []);
              final docs = (snap.data?.docs ?? [])
                  .where((d) =>
                      (d['expiresAt'] as Timestamp).compareTo(now) > 0 &&
                      !blocked.contains(d.id))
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
          ),
        ]),
      );
}
