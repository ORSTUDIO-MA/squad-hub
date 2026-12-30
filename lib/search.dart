import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'data.dart';
import 'perks.dart';
import 'player.dart';
import 'posts.dart';
import 'social.dart';
import 'squads_hub.dart';
import 'ui.dart';

/// مكان البحث: الإعلانات، اللاعبين والسكوادات
class SearchScreen extends StatelessWidget {
  final Map<String, dynamic> me;
  const SearchScreen({super.key, required this.me});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('البحث', style: TextStyle(fontWeight: FontWeight.w900)),
            bottom: const TabBar(tabs: [
              Tab(icon: AppIcon('fire'), text: 'الإعلانات'),
              Tab(icon: AppIcon('players'), text: 'اللاعبين'),
              Tab(icon: AppIcon('squad'), text: 'السكوادات'),
            ]),
          ),
          body: TabBarView(children: [
            PostsScreen(me: me),
            PlayersSearch(me: me),
            ListView(children: [SquadDirectory(me: me)]),
          ]),
        ),
      );
}

class PlayersSearch extends StatefulWidget {
  final Map<String, dynamic> me;
  const PlayersSearch({super.key, required this.me});
  @override
  State<PlayersSearch> createState() => _PlayersSearchState();
}

class _PlayersSearchState extends State<PlayersSearch> with AutomaticKeepAliveClientMixin {
  late Future<QuerySnapshot<Map<String, dynamic>>> users = load();
  String search = '';
  String? role;
  String? level;
  bool online = false;

  Future<QuerySnapshot<Map<String, dynamic>>> load() => db.collection('users').limit(150).get();

  @override
  bool get wantKeepAlive => true;

  Widget chip(String label, bool selected, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: ChoiceChip(
            label: Text(label), selected: selected, onSelected: (_) => setState(onTap)),
      );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final blocked = List<String>.from(widget.me['blocked'] as List? ?? []);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(12),
        child: TextField(
          onChanged: (v) => setState(() => search = v.trim().toLowerCase()),
          decoration: const InputDecoration(
              prefixIcon:
                  Padding(padding: EdgeInsets.all(10), child: AppIcon('search', size: 20)),
              hintText: 'قلب بالسمية ولا ID'),
        ),
      ),
      SizedBox(
        height: 44,
        child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            children: [
              chip('🟢 متصلين', online, () => online = !online),
              for (final r in roles)
                chip(r, role == r, () => role = role == r ? null : r),
              for (final l in levels)
                chip(l, level == l, () => level = level == l ? null : l),
            ]),
      ),
      Expanded(
        child: FutureBuilder(
          future: users,
          builder: (context, snap) {
            if (snap.hasError) return Center(child: Text('${snap.error}'));
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final docs = snap.data!.docs.where((d) {
              final p = d.data();
              return d.id != uid &&
                  !blocked.contains(d.id) &&
                  (role == null || p['role'] == role) &&
                  (level == null || p['level'] == level) &&
                  (!online || isOnline(p['lastSeen'])) &&
                  '${p['name']} ${p['gameId']}'.toLowerCase().contains(search);
            }).toList()
              ..sort((a, b) {
                int score(QueryDocumentSnapshot<Map<String, dynamic>> d) =>
                    (isOnline(d.data()['lastSeen']) ? 10 : 0) + Perks.rank(d.id);
                return score(b).compareTo(score(a));
              });
            return RefreshIndicator(
              onRefresh: () async {
                final next = load();
                setState(() => users = next);
                await next;
              },
              child: ListView(children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text('${docs.length} لاعب', style: const TextStyle(color: muted)),
                ),
                for (final d in docs)
                  PersonCard(
                    key: ValueKey(d.id),
                    id: d.id,
                    name: '${d.data()['name']}',
                    subtitle:
                        '${d.data()['role']} · ${d.data()['level']} · ${d.data()['country']}',
                    highlight: Perks.rank(d.id) >= 2,
                    onTap: () => openPlayer(context, d.id, '${widget.me['name']}'),
                    actions: [
                      if (isOnline(d.data()['lastSeen']))
                        const Icon(Icons.circle, size: 12, color: Color(0xFF3DFF8B)),
                      const SizedBox(width: 8),
                      const Icon(Icons.arrow_forward_ios, size: 14, color: muted),
                    ],
                  ),
              ]),
            );
          },
        ),
      ),
    ]);
  }
}
