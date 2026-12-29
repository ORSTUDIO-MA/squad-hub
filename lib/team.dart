import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'data.dart';
import 'ui.dart';

typedef Ref = DocumentReference<Map<String, dynamic>>;

/// دردشة السكواد
class ChatScreen extends StatefulWidget {
  final Ref squadRef;
  final String name;
  const ChatScreen({super.key, required this.squadRef, required this.name});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late final messages = widget.squadRef.collection('messages');
  late final stream = messages.orderBy('at', descending: true).limit(100).snapshots();
  final input = TextEditingController();

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void send() {
    final text = input.text.trim();
    if (text.isEmpty) return;
    input.clear();
    guard(context,
        () => messages.add({'uid': uid, 'name': widget.name, 'text': text, 'at': Timestamp.now()}));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('دردشة السكواد')),
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: StreamBuilder(
                stream: stream,
                builder: (context, snap) {
                  if (snap.hasError) return Center(child: Text('${snap.error}'));
                  final docs = snap.data?.docs ?? [];
                  return ListView(reverse: true, padding: const EdgeInsets.all(8), children: [
                    for (final m in docs)
                      Card(
                        color: m['uid'] == uid
                            ? Theme.of(context).colorScheme.primaryContainer
                            : null,
                        child: ListTile(
                          dense: true,
                          title: Text('${m['text']}'),
                          subtitle: Text('${m['name']}'),
                          onLongPress: () => m['uid'] == uid
                              ? guard(context, () => m.reference.delete())
                              : report(context, 'message/${widget.squadRef.id}/${m.id}'),
                        ),
                      ),
                  ]);
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: input,
                    maxLength: 500,
                    onSubmitted: (_) => send(),
                    decoration: const InputDecoration(hintText: 'كتب رسالة', counterText: ''),
                  ),
                ),
                IconButton(icon: const AppIcon('send'), onPressed: send),
              ]),
            ),
          ]),
        ),
      );
}

/// جدول التدريبات والماتشات
class ScheduleScreen extends StatefulWidget {
  final Ref squadRef;
  final bool leader;
  const ScheduleScreen({super.key, required this.squadRef, required this.leader});
  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  late final events = widget.squadRef.collection('events');
  late final stream = events.orderBy('at').snapshots();

  Future<void> add() async {
    final title = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تدريب ولا ماتش'),
        content: TextField(controller: title, maxLength: 60),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, title.text.trim()),
              child: const Text('التالي')),
        ],
      ),
    );
    if (text == null || text.isEmpty || !mounted) return;
    final now = DateTime.now();
    final day = await showDatePicker(
        context: context, firstDate: now, lastDate: now.add(const Duration(days: 90)));
    if (day == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.now());
    if (time == null || !mounted) return;
    final at = DateTime(day.year, day.month, day.day, time.hour, time.minute);
    await guard(context, () => events.add({'title': text, 'at': Timestamp.fromDate(at)}));
  }

  static String when(DateTime d) =>
      '${d.day}/${d.month} · ${d.hour}:${d.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('الجدول')),
        floatingActionButton: widget.leader
            ? FloatingActionButton(onPressed: add, child: const Icon(Icons.add))
            : null,
        body: StreamBuilder(
          stream: stream,
          builder: (context, snap) {
            if (snap.hasError) return Center(child: Text('${snap.error}'));
            final since = DateTime.now().subtract(const Duration(hours: 3));
            final docs = (snap.data?.docs ?? [])
                .where((e) => (e['at'] as Timestamp).toDate().isAfter(since))
                .toList();
            if (docs.isEmpty) return const Center(child: Text('ما كاين حتى موعد'));
            return ListView(children: [
              for (final e in docs)
                ListTile(
                  leading: const AppIcon('calendar', size: 32),
                  title: Text('${e['title']}'),
                  subtitle: Text(when((e['at'] as Timestamp).toDate())),
                  trailing: widget.leader
                      ? IconButton(
                          icon: const AppIcon('delete'),
                          onPressed: () => guard(context, () => e.reference.delete()))
                      : null,
                ),
            ]);
          },
        ),
      );
}
