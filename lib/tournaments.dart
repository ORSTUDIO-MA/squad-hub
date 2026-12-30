import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data.dart';
import 'pick.dart';
import 'ui.dart';

typedef Tournament = QueryDocumentSnapshot<Map<String, dynamic>>;

const tourStatus = {'open': 'التسجيل مفتوح', 'closed': 'التسجيل تسد', 'done': 'تسالات'};

String when(DateTime d) =>
    '${d.day}/${d.month} · ${d.hour}:${d.minute.toString().padLeft(2, '0')}';

class TournamentsScreen extends StatefulWidget {
  final bool admin;
  const TournamentsScreen({super.key, this.admin = false});
  @override
  State<TournamentsScreen> createState() => _TournamentsScreenState();
}

class _TournamentsScreenState extends State<TournamentsScreen> {
  final stream =
      db.collection('tournaments').orderBy('at', descending: true).limit(30).snapshots();

  Future<void> create() async {
    final title = TextEditingController();
    final info = TextEditingController();
    var mode = modes.first;
    var slots = 12;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: navy,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => Padding(
          padding: EdgeInsets.fromLTRB(
              16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(height: 24),
              TextField(
                  controller: title,
                  maxLength: 40,
                  decoration: const InputDecoration(labelText: 'سمية البطولة')),
              TextField(
                  controller: info,
                  maxLength: 200,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'القوانين والمعلومات')),
              Choices(
                  title: 'المود',
                  icon: 'tactics',
                  items: modes,
                  value: mode,
                  onChanged: (v) => update(() => mode = v)),
              Wrap(spacing: 8, children: [
                for (final n in const [4, 8, 12, 16, 32])
                  ChoiceChip(
                      label: Text('$n سكواد'),
                      selected: slots == n,
                      onSelected: (_) => update(() => slots = n)),
              ]),
              const SizedBox(height: 12),
              GradientButton(
                  label: 'اختار الوقت ونشر',
                  icon: 'calendar',
                  onPressed: () => Navigator.pop(context, true)),
            ]),
          ),
        ),
      ),
    );
    if (ok != true || title.text.trim().isEmpty || !mounted) return;
    final now = DateTime.now();
    final day = await showDatePicker(
        context: context, firstDate: now, lastDate: now.add(const Duration(days: 180)));
    if (day == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.now());
    if (time == null || !mounted) return;
    await guard(
        context,
        () => db.collection('tournaments').add({
              'title': title.text.trim(),
              'info': info.text.trim(),
              'mode': mode,
              'slots': slots,
              'status': 'open',
              'winner': '',
              'at': Timestamp.fromDate(
                  DateTime(day.year, day.month, day.day, time.hour, time.minute)),
            }));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: brandBar(),
        floatingActionButton: widget.admin
            ? FloatingActionButton.extended(
                onPressed: create,
                icon: const AppIcon('create'),
                label: const Text('بطولة جديدة'))
            : null,
        body: StreamBuilder(
          stream: stream,
          builder: (context, snap) {
            if (snap.hasError) return Center(child: Text('${snap.error}'));
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final docs = snap.data!.docs;
            if (docs.isEmpty) return const Center(child: Text('ما كاين حتى بطولة دابا'));
            return ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
              for (final d in docs)
                TournamentCard(key: ValueKey(d.id), tournament: d, admin: widget.admin),
            ]);
          },
        ),
      );
}

class TournamentCard extends StatefulWidget {
  final Tournament tournament;
  final bool admin;
  const TournamentCard({super.key, required this.tournament, required this.admin});
  @override
  State<TournamentCard> createState() => _TournamentCardState();
}

class _TournamentCardState extends State<TournamentCard> {
  late final teams = widget.tournament.reference.collection('teams');
  late final stream = teams.snapshots();
  final mine = db.collection('squads').where('members', arrayContains: uid).limit(1).snapshots();

  Future<String?> ask(String title) {
    final input = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(controller: input, maxLength: 80),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, input.text.trim()),
              child: const Text('تأكيد')),
        ],
      ),
    );
  }

  Future<void> manage(String action, List<QueryDocumentSnapshot> registered) async {
    final ref = widget.tournament.reference;
    if (action == 'winner') {
      final name = await ask('شكون ربح؟');
      if (name == null || name.isEmpty || !mounted) return;
      await guard(context, () => ref.update({'winner': name, 'status': 'done'}));
    } else if (action == 'room') {
      final room = await ask('ID وكلمة السر ديال الروم');
      if (room == null || room.isEmpty || !mounted) return;
      await guard(context, () async {
        for (final t in registered) {
          await t.reference.collection('secret').doc('room').set({'text': room});
        }
        if (mounted) toast(context, 'تصيفط لـ ${registered.length} سكواد');
      });
    } else if (action == 'delete') {
      await guard(context, () => ref.delete());
    } else {
      await guard(context, () => ref.update({'status': action}));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tournament.data();
    final at = (t['at'] as Timestamp).toDate();
    final status = '${t['status']}';
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: heroBox(),
      child: StreamBuilder(
        stream: stream,
        builder: (context, snap) {
          final registered = snap.data?.docs ?? [];
          final slots = (t['slots'] as num).toInt();
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const AppIcon('crown', size: 38),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${t['title']}',
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
                  Text('${t['mode']} · ${when(at)}',
                      style: const TextStyle(color: cyan)),
                ]),
              ),
              if (widget.admin)
                PopupMenuButton<String>(
                  onSelected: (a) => manage(a, registered),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'open', child: Text('حل التسجيل')),
                    PopupMenuItem(value: 'closed', child: Text('سد التسجيل')),
                    PopupMenuItem(value: 'room', child: Text('صيفط الروم للمسجلين')),
                    PopupMenuItem(value: 'winner', child: Text('حدد الفائز')),
                    PopupMenuItem(value: 'delete', child: Text('مسح البطولة')),
                  ],
                ),
            ]),
            if ('${t['info']}'.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('${t['info']}', style: const TextStyle(height: 1.5)),
              ),
            const SizedBox(height: 10),
            LinearProgressIndicator(
                value: (registered.length / slots).clamp(0, 1).toDouble(),
                minHeight: 8,
                borderRadius: BorderRadius.circular(8),
                color: cyan),
            const SizedBox(height: 4),
            Text('${registered.length} / $slots سكواد · ${tourStatus[status] ?? ''}',
                style: const TextStyle(color: muted, fontSize: 12)),
            if ('${t['winner']}'.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('🏆 الفائز: ${t['winner']}',
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w900, color: Color(0xFFFFC83D))),
              ),
            if (registered.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final r in registered)
                    InputChip(
                      label: Text('[${r['tag']}] ${r['name']}'),
                      onDeleted: widget.admin
                          ? () => guard(context, () => r.reference.delete())
                          : null,
                    ),
                ]),
              ),
            const SizedBox(height: 10),
            StreamBuilder(
              stream: mine,
              builder: (context, squads) {
                final docs = squads.data?.docs ?? [];
                if (docs.isEmpty) {
                  return const Text('خاصك سكواد باش تشارك', style: TextStyle(color: muted));
                }
                final squad = docs.first;
                final leader = squad['leaderId'] == uid;
                final joined = registered.any((r) => r.id == squad.id);
                if (joined) {
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const Text('✅ السكواد ديالك مسجل', textAlign: TextAlign.center),
                    RoomInfo(team: teams.doc(squad.id)),
                    if (leader && status == 'open')
                      TextButton(
                          onPressed: () =>
                              guard(context, () => teams.doc(squad.id).delete()),
                          child: const Text('انسحب')),
                  ]);
                }
                if (status != 'open') return const SizedBox();
                if (registered.length >= slots) return const Text('البلايص عمرو');
                if (!leader) return const Text('القائد هو اللي كيسجل السكواد');
                return GradientButton(
                    label: 'سجل السكواد',
                    icon: 'join',
                    onPressed: () => guard(
                        context,
                        () => teams.doc(squad.id).set({
                              'name': squad['name'],
                              'tag': squad['tag'],
                              'leaderId': uid,
                              'at': FieldValue.serverTimestamp(),
                            })));
              },
            ),
          ]);
        },
      ),
    );
  }
}

/// معلومات الروم: كيشوفوها غير أعضاء السكواد المسجل
class RoomInfo extends StatefulWidget {
  final DocumentReference<Map<String, dynamic>> team;
  const RoomInfo({super.key, required this.team});
  @override
  State<RoomInfo> createState() => _RoomInfoState();
}

class _RoomInfoState extends State<RoomInfo> {
  late final stream = widget.team.collection('secret').doc('room').snapshots();

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: stream,
        builder: (context, snap) {
          final text = snap.data?.data()?['text'] as String?;
          if (text == null) return const SizedBox();
          return Card(
            child: ListTile(
              leading: const AppIcon('lock', size: 28),
              title: Text(text),
              subtitle: const Text('ضغط باش تنسخ · ما تشاركوش'),
              onTap: () async {
                await Clipboard.setData(ClipboardData(text: text));
                if (context.mounted) toast(context, 'تنسخ');
              },
            ),
          );
        },
      );
}
