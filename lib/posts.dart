import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'card.dart';
import 'chat.dart';
import 'data.dart';
import 'pick.dart';
import 'squad.dart';
import 'player.dart';
import 'squads_hub.dart';
import 'perks.dart';
import 'ui.dart';

class PostsScreen extends StatefulWidget {
  final Map<String, dynamic> me;
  const PostsScreen({super.key, required this.me});
  @override
  State<PostsScreen> createState() => _PostsScreenState();
}

class _PostsScreenState extends State<PostsScreen> {
  final stream = db.collection('posts').orderBy('createdAt', descending: true).limit(40).snapshots();
  final leading = db.collection('squads').where('leaderId', isEqualTo: uid).limit(1).snapshots();
  Squad? mySquad;
  StreamSubscription? leadingSub;
  String? role;
  String? level;
  String search = '';
  String? type;
  String? country;
  String? mode;
  String? time;
  bool micOnly = false;

  /// إعلان كامل بالاختيار بلا كتابة
  Future<void> publish() async {
    String pick(String key, List<String> items) {
      final v = widget.me[key];
      return items.contains(v) ? v as String : items.first;
    }

    var role = pick('role', roles);
    var level = pick('level', levels);
    var time = pick('time', playTimes);
    var mode = pick('mode', modes);
    var mic = widget.me['mic'] != false;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: navy,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => SizedBox(
          height: MediaQuery.of(context).size.height * .85,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            const Text('إعلان جديد',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
            const SizedBox(height: 12),
            Choices(title: 'الرول', icon: 'crosshair', items: roles, value: role,
                onChanged: (v) => update(() => role = v)),
            Choices(title: 'المستوى', icon: 'level', items: levels, value: level,
                onChanged: (v) => update(() => level = v)),
            Choices(title: 'المود', icon: 'tactics', items: modes, value: mode,
                onChanged: (v) => update(() => mode = v)),
            Choices(title: 'وقت اللعب', icon: 'history', items: playTimes, value: time,
                onChanged: (v) => update(() => time = v)),
            SwitchListTile(
                value: mic,
                title: const Text('الميكرو ضروري'),
                onChanged: (v) => update(() => mic = v)),
            GradientButton(
                label: 'نشر الإعلان',
                icon: 'send',
                onPressed: () => Navigator.pop(context, true)),
          ]),
        ),
      ),
    );
    if (ok != true || !mounted) return;
    await guard(context, () async {
      // يلا كنتي قائد، الإعلان كيتنشر باسم السكواد
      final mine = await db.collection('squads').where('leaderId', isEqualTo: uid).limit(1).get();
      final squad = mine.docs.isEmpty ? null : mine.docs.first;
      // وثيقة وحدة لكل مستخدم = إعلان واحد فالنسخة الفابور
      await db.doc('posts/$uid').set({
        'type': squad == null ? 'player' : 'squad',
        'squadId': squad?.id,
        'name': squad == null ? widget.me['name'] : squad['name'],
        'role': role,
        'level': level,
        'country': widget.me['country'],
        'mode': mode,
        'time': time,
        'mic': mic,
        'text': '',
        if (widget.me['photo'] != null) 'photo': widget.me['photo'],
        'createdAt': FieldValue.serverTimestamp(),
        'expiresAt': Timestamp.fromDate(DateTime.now().add(const Duration(days: 7))),
      });
      if (mounted) toast(context, 'تنشر الإعلان');
    });
  }

  Future<void> join(String squadId) => guard(context, () async {
        final mine =
            await db.collection('squads').where('members', arrayContains: uid).limit(1).get();
        if (mine.docs.isNotEmpty) {
          if (mounted) toast(context, 'راك ديجا فسكواد، خرج منو أولاً');
          return;
        }
        await db.doc('squads/$squadId/requests/$uid').set({
          'name': widget.me['name'],
          'role': widget.me['role'],
          'at': FieldValue.serverTimestamp(),
        });
        if (mounted) toast(context, 'تصيفط الطلب');
      });

  int get activeFilters =>
      [role, level, country, mode, time].where((x) => x != null).length + (micOnly ? 1 : 0);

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

          return SizedBox(
            height: MediaQuery.of(context).size.height * .85,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              group('الرول', 'crosshair', roles, role, (v) => role = v),
              group('المستوى', 'level', levels, level, (v) => level = v),
              group('المود', 'tactics', modes, mode, (v) => mode = v),
              group('وقت اللعب', 'history', playTimes, time, (v) => time = v),
              group('البلد', 'map_pin', countries, country, (v) => country = v),
              SwitchListTile(
                  value: micOnly,
                  title: const Text('غير اللي الميكرو عندهم ضروري'),
                  onChanged: (v) => apply(() => micOnly = v)),
              GradientButton(
                  label: 'تطبيق', icon: 'check', onPressed: () => Navigator.pop(context)),
              TextButton(
                  onPressed: () => apply(() {
                        role = level = country = mode = time = null;
                        micOnly = false;
                      }),
                  child: const Text('مسح الفلترة')),
            ]),
          );
        }),
      );

  @override
  void initState() {
    super.initState();
    leadingSub = leading.listen((s) {
      if (mounted) setState(() => mySquad = s.docs.isEmpty ? null : s.docs.first);
    }, onError: (_) {});
  }

  @override
  void dispose() {
    leadingSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final blocked = List<String>.from(widget.me['blocked'] as List? ?? []);
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
          heroTag: 'publish',
          onPressed: publish, icon: const AppIcon('create'), label: const Text('إعلان')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Wrap(spacing: 8, children: [
            for (final t in const [
              (null, 'الكل'),
              ('player', 'لاعبين'),
              ('squad', 'سكوادات'),
            ])
              ChoiceChip(
                label: Text(t.$2),
                selected: type == t.$1,
                onSelected: (_) => setState(() => type = t.$1),
              ),
          ]),
        ),
        TextButton.icon(
            onPressed: openFilters,
            icon: const Icon(Icons.tune),
            label: Text(activeFilters == 0 ? 'فلترة' : 'فلترة ($activeFilters)')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: TextField(
            decoration: const InputDecoration(
                prefixIcon: Padding(
                    padding: EdgeInsets.all(10), child: AppIcon('search', size: 20)), hintText: 'قلب بالسمية ولا البلد'),
            onChanged: (v) => setState(() => search = v.trim().toLowerCase()),
          ),
        ),
        Expanded(
          child: StreamBuilder(
            stream: stream,
            builder: (context, snap) {
              if (snap.hasError) return Center(child: Text('${snap.error}'));
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              final now = Timestamp.now();
              final docs = snap.data!.docs.where((d) {
                final p = d.data();
                return (p['expiresAt'] as Timestamp).compareTo(now) > 0 &&
                    !blocked.contains(d.id) &&
                    (role == null || p['role'] == role) &&
                    (level == null || p['level'] == level) &&
                    (country == null || p['country'] == country) &&
                    (mode == null || p['mode'] == mode) &&
                    (time == null || p['time'] == time) &&
                    (!micOnly || p['mic'] == true) &&
                    (type == null || p['type'] == type) &&
                    '${p['name']} ${p['country']}'.toLowerCase().contains(search);
              }).toList();
              // إعلانات Premium و Plus كيبانو هوما اللولين
              docs.sort((a, b) {
                final byPlan = (Perks.rank(b.id) >= 2 ? Perks.rank(b.id) : 0)
                    .compareTo(Perks.rank(a.id) >= 2 ? Perks.rank(a.id) : 0);
                return byPlan != 0
                    ? byPlan
                    : (b['createdAt'] as Timestamp? ?? now)
                        .compareTo(a['createdAt'] as Timestamp? ?? now);
              });
              if (docs.isEmpty) return const Center(child: Text('ما كاين حتى إعلان دابا'));
              return ListView.builder(
                  padding: const EdgeInsets.only(bottom: 90),
                  itemCount: docs.length + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) return const SponsorCard();
                    final d = docs[index - 1];
                    return PostCard(
                    owner: d.id,
                    post: d.data(),
                    onProfile: () => openPlayer(context, d.id, '${widget.me['name']}'),
                    onMessage: d.id == uid
                        ? null
                        : () => openPrivateChat(
                            context, d.id, '${d['name']}', '${widget.me['name']}'),
                    actionLabel: d.id == uid
                        ? 'حذف'
                        : d['type'] == 'squad'
                            ? 'طلب انضمام'
                            : mySquad != null
                                ? 'دعوة للسكواد'
                                : '',
                    actionIcon: d.id == uid ? 'delete' : 'join',
                    onAction: d.id == uid
                        ? () => guard(context, () => d.reference.delete())
                        : d['type'] == 'squad'
                            ? () => join(d['squadId'] as String)
                            : mySquad != null
                                ? () => invite(context, mySquad!, d.id, '${d['name']}')
                                : null,
                    menu: d.id == uid
                        ? null
                        : PopupMenuButton<String>(
                            onSelected: (action) {
                              if (action == 'report') {
                                report(context, 'post/${d.id}', about: d.id);
                              } else {
                                guard(
                                    context,
                                    () => db.doc('users/$uid').update({
                                          'blocked': FieldValue.arrayUnion([d.id])
                                        }));
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(value: 'report', child: Text('بلاغ')),
                              PopupMenuItem(value: 'block', child: Text('حظر')),
                            ],
                          ),
                  );
                  });
            },
          ),
        ),
      ]),
    );
  }
}
