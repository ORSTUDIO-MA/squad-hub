import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'avatar.dart';
import 'data.dart';
import 'perks.dart';
import 'pick.dart';
import 'player.dart';
import 'social.dart';
import 'squads_hub.dart';
import 'ui.dart';

typedef UserDoc = QueryDocumentSnapshot<Map<String, dynamic>>;

/// مكان البحث: اللاعبين والسكوادات
class SearchScreen extends StatefulWidget {
  final Map<String, dynamic> me;
  const SearchScreen({super.key, required this.me});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> with SingleTickerProviderStateMixin {
  late final tabs = TabController(length: 2, vsync: this);
  late Future<QuerySnapshot<Map<String, dynamic>>> users = load();
  String search = '';
  String? role;
  String? level;
  String? country;
  String? goal;
  bool online = false;

  Future<QuerySnapshot<Map<String, dynamic>>> load() => db.collection('users').limit(100).get();

  @override
  void initState() {
    super.initState();
    tabs.addListener(() {
      if (!tabs.indexIsChanging) setState(() {});
    });
  }

  @override
  void dispose() {
    tabs.dispose();
    super.dispose();
  }

  int get count => tabs.index == 1
      ? (goal == null ? 0 : 1)
      : [role, level, country].where((x) => x != null).length + (online ? 1 : 0);

  Future<void> openFilters() => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: navy,
        builder: (context) => StatefulBuilder(builder: (context, update) {
          void apply(VoidCallback change) {
            setState(change);
            update(() {});
          }

          Widget group(String title, String icon, List<String> items, String? value,
                  ValueChanged<String?> set) =>
              Choices(
                  title: title,
                  icon: icon,
                  items: ['الكل', ...items],
                  value: value ?? 'الكل',
                  onChanged: (v) => apply(() => set(v == 'الكل' ? null : v)));

          return ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .8),
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(16), children: [
              if (tabs.index == 1)
                group('هدف السكواد', 'trophy', squadGoals, goal, (v) => goal = v)
              else ...[
                SwitchListTile(
                    value: online,
                    title: const Text('🟢 غير المتصلين'),
                    onChanged: (v) => apply(() => online = v)),
                group('الرول', 'crosshair', roles, role, (v) => role = v),
                group('المستوى', 'level', levels, level, (v) => level = v),
                group('البلد', 'map_pin', countries, country, (v) => country = v),
              ],
              GradientButton(
                  label: 'تطبيق', icon: 'check', onPressed: () => Navigator.pop(context)),
              TextButton(
                  onPressed: () => apply(() {
                        role = level = country = goal = null;
                        online = false;
                      }),
                  child: const Text('مسح الفلترة')),
            ]),
          );
        }),
      );

  Widget players() {
    final blocked = List<String>.from(widget.me['blocked'] as List? ?? []);
    return FutureBuilder(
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
              (country == null || p['country'] == country) &&
              (!online || isOnline(p['lastSeen'])) &&
              '${p['name']} ${p['gameId']}'.toLowerCase().contains(search);
        }).toList();
        int score(UserDoc d) => (isOnline(d.data()['lastSeen']) ? 10 : 0) + Perks.rank(d.id);
        docs.sort((a, b) => score(b).compareTo(score(a)));
        if (docs.isEmpty) return const Center(child: Text('ما لقينا حتى لاعب'));
        return RefreshIndicator(
          onRefresh: () async {
            final next = load();
            setState(() => users = next);
            await next;
          },
          // كنرسمو غير اللي باين فالشاشة
          child: ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, i) => row(docs[i]),
          ),
        );
      },
    );
  }

  Widget row(UserDoc d) {
    final p = d.data();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: cardBox(Perks.rank(d.id) >= 2 ? planColors[Perks.of(d.id)]! : line),
      child: ListTile(
        leading: Avatar(
            id: d.id,
            frame: p['frame'] as String?,
            name: '${p['name']}',
            photo: p['photo'] as String?,
            size: 48),
        title: PlanName(d.id, '${p['name']}',
            style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text('${p['role']} · ${p['level']} · ${p['country']}',
            style: const TextStyle(color: muted)),
        trailing: isOnline(p['lastSeen'])
            ? const Icon(Icons.circle, size: 12, color: Color(0xFF3DFF8B))
            : null,
        onTap: () => openPlayer(context, d.id, '${widget.me['name']}'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('البحث', style: TextStyle(fontWeight: FontWeight.w900)),
        ),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Row(children: [
              Expanded(
                child: TextField(
                  onChanged: (v) => setState(() => search = v.trim().toLowerCase()),
                  decoration: InputDecoration(
                      prefixIcon: const Padding(
                          padding: EdgeInsets.all(10), child: AppIcon('search', size: 20)),
                      hintText: tabs.index == 0 ? 'قلب على لاعب' : 'قلب على سكواد'),
                ),
              ),
              const SizedBox(width: 8),
              // فاليسار (الواجهة من اليمين لليسار)
              Badge(
                isLabelVisible: count > 0,
                label: Text('$count'),
                child: IconButton.filled(
                    tooltip: 'فلترة',
                    onPressed: openFilters,
                    style: IconButton.styleFrom(
                        backgroundColor: purple, padding: const EdgeInsets.all(14)),
                    icon: const Icon(Icons.tune, color: Colors.white)),
              ),
            ]),
          ),
          TabBar(controller: tabs, tabs: const [
            Tab(text: 'اللاعبين'),
            Tab(text: 'السكوادات'),
          ]),
          Expanded(
            child: TabBarView(controller: tabs, children: [
              players(),
              ListView(children: [SquadDirectory(me: widget.me, query: search, goal: goal)]),
            ]),
          ),
        ]),
      );
}
