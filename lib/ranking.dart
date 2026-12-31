import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'avatar.dart';
import 'data.dart';
import 'ui.dart';

const goldColor = Color(0xFFFFC83D);

/// ترتيب السكوادات حسب البطولات لي ربحو
class RankingScreen extends StatefulWidget {
  const RankingScreen({super.key});
  @override
  State<RankingScreen> createState() => _RankingScreenState();
}

class _RankingScreenState extends State<RankingScreen> {
  late final ranking = load();

  Future<List<(String, String, String?, int)>> load() async {
    final done = await db.collection('tournaments').where('status', isEqualTo: 'done').get();
    final wins = <String, int>{};
    final names = <String, String>{};
    for (final d in done.docs) {
      final id = d.data()['winnerId'] as String?;
      if (id == null) continue;
      wins[id] = (wins[id] ?? 0) + 1;
      names[id] = '${d.data()['winner']}';
    }
    final top = wins.keys.toList()..sort((a, b) => wins[b]!.compareTo(wins[a]!));
    return Future.wait([
      for (final id in top.take(20))
        db.doc('squads/$id').get().then(
            (s) => (id, names[id]!, s.data()?['logo'] as String?, wins[id]!))
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: brandBar(),
        body: FutureBuilder(
          future: ranking,
          builder: (context, snap) {
            if (snap.hasError) return Center(child: Text('${snap.error}'));
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final list = snap.data!;
            return ListView(padding: const EdgeInsets.all(12), children: [
              const Center(child: AppIcon('trophy', size: 80)),
              const Text('ترتيب السكوادات',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
              const SizedBox(height: 12),
              if (list.isEmpty)
                const Text('الترتيب كيبدا من أول بطولة كتسالا',
                    textAlign: TextAlign.center, style: TextStyle(color: muted)),
              for (var i = 0; i < list.length; i++)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: cardBox(i < 3 ? goldColor : line),
                  child: ListTile(
                    leading: Row(mainAxisSize: MainAxisSize.min, children: [
                      SizedBox(
                          width: 32,
                          child: Text(i < 3 ? ['🥇', '🥈', '🥉'][i] : '${i + 1}',
                              style: const TextStyle(fontSize: 20))),
                      Avatar(name: list[i].$2, photo: list[i].$3),
                    ]),
                    title: Text(list[i].$2, style: const TextStyle(fontWeight: FontWeight.w900)),
                    trailing: Text('${list[i].$4} 🏆',
                        style: const TextStyle(fontSize: 18, color: goldColor)),
                  ),
                ),
            ]);
          },
        ),
      );
}

/// البطولات لي ربح السكواد
class SquadTrophies extends StatefulWidget {
  final String squadId;
  const SquadTrophies({super.key, required this.squadId});
  @override
  State<SquadTrophies> createState() => _SquadTrophiesState();
}

class _SquadTrophiesState extends State<SquadTrophies> {
  late final stream =
      db.collection('tournaments').where('winnerId', isEqualTo: widget.squadId).snapshots();

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: stream,
        builder: (context, snap) {
          final docs = snap.data?.docs ?? <QueryDocumentSnapshot<Map<String, dynamic>>>[];
          return Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.all(16),
            decoration: cardBox(goldColor),
            child: Column(children: [
              const AppIcon('trophy', size: 56),
              Text('${docs.length}',
                  style: const TextStyle(
                      fontSize: 36, fontWeight: FontWeight.w900, color: goldColor)),
              const Text('بطولات ربحها السكواد', style: TextStyle(color: muted)),
              for (final d in docs)
                ListTile(
                    dense: true,
                    leading: const Text('🏆', style: TextStyle(fontSize: 20)),
                    title: Text('${d.data()['title']}')),
            ]),
          );
        },
      );
}
