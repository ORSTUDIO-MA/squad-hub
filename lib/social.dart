import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'data.dart';
import 'player.dart';
import 'squads_hub.dart';
import 'ui.dart';

bool isOnline(Object? lastSeen) =>
    lastSeen is Timestamp && DateTime.now().difference(lastSeen.toDate()).inMinutes.abs() < 7;

/// كيسجل بلي اللاعب متصل (مرة كل 4 دقايق)
class Heartbeat extends StatefulWidget {
  final Widget child;
  const Heartbeat({super.key, required this.child});
  @override
  State<Heartbeat> createState() => _HeartbeatState();
}

class _HeartbeatState extends State<Heartbeat> with WidgetsBindingObserver {
  Timer? timer;
  DateTime last = DateTime(2000);

  void beat() {
    if (DateTime.now().difference(last).inMinutes < 3) return;
    last = DateTime.now();
    db.doc('users/$uid').update({'lastSeen': FieldValue.serverTimestamp()}).ignore();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    beat();
    timer = Timer.periodic(const Duration(minutes: 4), (_) {
      final state = WidgetsBinding.instance.lifecycleState;
      if (state == null || state == AppLifecycleState.resumed) beat();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) beat();
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class OnlineDot extends StatelessWidget {
  final bool online;
  const OnlineDot(this.online, {super.key});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.circle,
            size: 10, color: online ? const Color(0xFF3DFF8B) : const Color(0xFF6A6D8F)),
        const SizedBox(width: 5),
        Text(online ? 'متصل دابا' : 'ما متصلش',
            style: const TextStyle(color: muted, fontSize: 12)),
      ]);
}

/// زر الأصدقاء فبروفايل لاعب
class FriendButton extends StatefulWidget {
  final String id;
  const FriendButton({super.key, required this.id});
  @override
  State<FriendButton> createState() => _FriendButtonState();
}

class _FriendButtonState extends State<FriendButton> {
  final stream = db.doc('users/$uid').snapshots();

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: stream,
        builder: (context, snap) {
          final friend = (snap.data?.data()?['friends'] as List? ?? []).contains(widget.id);
          return OutlinedButton.icon(
            icon: Icon(friend ? Icons.star : Icons.star_border, color: const Color(0xFFFFC83D)),
            label: Text(friend ? 'فالأصدقاء · حيدو' : 'زيدو للأصدقاء'),
            onPressed: () => guard(
                context,
                () => db.doc('users/$uid').update({
                      'friends': friend
                          ? FieldValue.arrayRemove([widget.id])
                          : FieldValue.arrayUnion([widget.id])
                    })),
          );
        },
      );
}

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});
  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  late final friends = load();

  Future<List<DocumentSnapshot<Map<String, dynamic>>>> load() async {
    final me = await db.doc('users/$uid').get();
    final ids = List<String>.from(me.data()?['friends'] as List? ?? []);
    final docs = await Future.wait([for (final id in ids) db.doc('users/$id').get()]);
    return docs.where((d) => d.exists).toList()
      ..sort((a, b) =>
          (isOnline(b.data()?['lastSeen']) ? 1 : 0) - (isOnline(a.data()?['lastSeen']) ? 1 : 0));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: brandBar(),
        body: FutureBuilder(
          future: friends,
          builder: (context, snap) {
            if (snap.hasError) return Center(child: Text('${snap.error}'));
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final docs = snap.data!;
            if (docs.isEmpty) {
              return const Center(child: Text('دخل لبروفايل شي لاعب وزيدو للأصدقاء'));
            }
            return ListView(children: [
              const SectionTitle('players', 'الأصدقاء ديالي'),
              for (final d in docs)
                PersonCard(
                  id: d.id,
                  name: '${d.data()!['name']}',
                  subtitle: '${d.data()!['role']} · ${d.data()!['level']}',
                  onTap: () => openPlayer(context, d.id, ''),
                  actions: [OnlineDot(isOnline(d.data()!['lastSeen']))],
                ),
            ]);
          },
        ),
      );
}
