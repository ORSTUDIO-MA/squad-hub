import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'data.dart';

class PostsScreen extends StatefulWidget {
  final Map<String, dynamic> me;
  const PostsScreen({super.key, required this.me});
  @override
  State<PostsScreen> createState() => _PostsScreenState();
}

class _PostsScreenState extends State<PostsScreen> {
  final stream = db.collection('posts').orderBy('createdAt', descending: true).limit(100).snapshots();
  String? role;
  String? level;
  String search = '';

  Future<void> publish() async {
    final text = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إعلان جديد'),
        content: TextField(
            controller: text,
            maxLength: 200,
            maxLines: 3,
            decoration: const InputDecoration(hintText: 'وقت اللعب، الشروط، الميكرو...')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('نشر')),
        ],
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
        'role': widget.me['role'],
        'level': widget.me['level'],
        'country': widget.me['country'],
        'text': text.text.trim(),
        'createdAt': FieldValue.serverTimestamp(),
        'expiresAt': Timestamp.fromDate(DateTime.now().add(const Duration(days: 7))),
      });
    });
  }

  Future<void> join(String squadId) => guard(context, () async {
        await db.doc('squads/$squadId/requests/$uid').set({
          'name': widget.me['name'],
          'role': widget.me['role'],
        });
        if (mounted) toast(context, 'تصيفط الطلب');
      });

  Widget filter(String hint, String? value, List<String> items, ValueChanged<String?> onChanged) =>
      DropdownButton<String?>(
        value: value,
        hint: Text(hint),
        items: [
          DropdownMenuItem(value: null, child: Text('كل $hint')),
          for (final i in items) DropdownMenuItem(value: i, child: Text(i)),
        ],
        onChanged: (v) => setState(() => onChanged(v)),
      );

  @override
  Widget build(BuildContext context) {
    final blocked = List<String>.from(widget.me['blocked'] as List? ?? []);
    return Scaffold(
      appBar: AppBar(title: const Text('الإعلانات · $gameName')),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: publish, icon: const Icon(Icons.add), label: const Text('إعلان')),
      body: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          filter('الرولات', role, roles, (v) => role = v),
          filter('المستويات', level, levels, (v) => level = v),
        ]),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: TextField(
            decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search), hintText: 'قلب بالسمية ولا البلد'),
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
                    '${p['name']} ${p['country']}'.toLowerCase().contains(search);
              }).toList();
              if (docs.isEmpty) return const Center(child: Text('ما كاين حتى إعلان دابا'));
              return ListView(children: [
                for (final d in docs)
                  Card(
                    child: ListTile(
                      title: Text(d['type'] == 'squad'
                          ? '${d['name']} كيقلب على لاعب'
                          : '${d['name']} كيقلب على سكواد'),
                      subtitle: Text('${d['role']} · ${d['level']} · ${d['country']}\n${d['text']}'),
                      trailing: PopupMenuButton<String>(
                        onSelected: (action) {
                          switch (action) {
                            case 'join':
                              join(d['squadId'] as String);
                            case 'report':
                              report(context, 'post/${d.id}');
                            case 'block':
                              guard(
                                  context,
                                  () => db.doc('users/$uid').update({
                                        'blocked': FieldValue.arrayUnion([d.id])
                                      }));
                            case 'delete':
                              guard(context, () => d.reference.delete());
                          }
                        },
                        itemBuilder: (_) => [
                          if (d.id == uid)
                            const PopupMenuItem(value: 'delete', child: Text('حذف'))
                          else ...[
                            if (d['type'] == 'squad')
                              const PopupMenuItem(value: 'join', child: Text('طلب انضمام')),
                            const PopupMenuItem(value: 'report', child: Text('بلاغ')),
                            const PopupMenuItem(value: 'block', child: Text('حظر')),
                          ],
                        ],
                      ),
                    ),
                  ),
              ]);
            },
          ),
        ),
      ]),
    );
  }
}
