import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'data.dart';
import 'perks.dart';
import 'ui.dart';

const ticketTypes = ['مشكل تقني', 'مشكل مع لاعب', 'الحساب', 'اقتراح'];
const ticketStatus = {'open': 'فانتظار الرد', 'answered': 'تجاوبات', 'closed': 'تسالات'};

String ticketTime(Object? value) {
  if (value is! Timestamp) return '';
  final d = value.toDate();
  String two(int n) => '$n'.padLeft(2, '0');
  return '${d.day}/${d.month} ${two(d.hour)}:${two(d.minute)}';
}

Future<void> newTicket(BuildContext context) async {
  final input = TextEditingController();
  var type = ticketTypes.first;
  final send = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: navy,
    builder: (context) => StatefulBuilder(
      builder: (context, update) => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final t in ticketTypes)
              ChoiceChip(
                  label: Text(t), selected: type == t, onSelected: (_) => update(() => type = t)),
          ]),
          const SizedBox(height: 12),
          TextField(
              controller: input,
              maxLength: 500,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'شرح لينا المشكل')),
          GradientButton(
              label: 'صيفط', icon: 'send', onPressed: () => Navigator.pop(context, true)),
        ]),
      ),
    ),
  );
  final text = input.text.trim();
  if (send != true || text.isEmpty || !context.mounted) return;
  await guard(context, () async {
    final profile = await db.doc('users/$uid').get();
    final ticket = db.collection('tickets').doc();
    await ticket.set({
      'from': uid,
      'name': profile.data()?['name'] ?? '—',
      'type': type,
      'status': 'open',
      'userUnread': false,
      'lastText': text,
      'lastAt': FieldValue.serverTimestamp(),
    });
    await ticket
        .collection('messages')
        .add({'uid': uid, 'text': text, 'at': FieldValue.serverTimestamp()});
    if (context.mounted) toast(context, 'وصلتنا الرسالة');
  });
}

/// محادثة مباشرة وحدة بين اللاعب والدعم: tickets/{uid اللاعب}
Future<void> openSupportChat(BuildContext context, {String? player, String? name}) async {
  final admin = player != null;
  final ticket = db.doc('tickets/${player ?? uid}');
  await guard(context, () async {
    final doc = await ticket.get();
    if (!doc.exists) {
      final me = admin ? null : await db.doc('users/$uid').get();
      await ticket.set({
        'from': player ?? uid,
        'name': name ?? me?.data()?['name'] ?? '—',
        'type': 'دردشة مباشرة',
        'status': 'closed',
        'userUnread': false,
        'lastText': '',
        'lastAt': FieldValue.serverTimestamp(),
      });
    }
    if (!context.mounted) return;
    Navigator.push(context,
        MaterialPageRoute(builder: (_) => TicketScreen(ticket: ticket, admin: admin)));
  });
}

/// زر الدعم مع عدد الردود الجديدة
class SupportBadge extends StatefulWidget {
  final Widget child;
  const SupportBadge({super.key, required this.child});
  @override
  State<SupportBadge> createState() => _SupportBadgeState();
}

class _SupportBadgeState extends State<SupportBadge> {
  final stream = db.collection('tickets').where('from', isEqualTo: uid).snapshots();

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: stream,
        builder: (context, snap) {
          final count =
              (snap.data?.docs ?? []).where((d) => d.data()['userUnread'] == true).length;
          return Badge(isLabelVisible: count > 0, label: Text('$count'), child: widget.child);
        },
      );
}

class TicketTile extends StatelessWidget {
  final QueryDocumentSnapshot<Map<String, dynamic>> ticket;
  final bool admin;
  const TicketTile({super.key, required this.ticket, this.admin = false});

  @override
  Widget build(BuildContext context) {
    final t = ticket.data();
    final fresh = admin ? t['status'] == 'open' : t['userUnread'] == true;
    return Card(
      child: ListTile(
        leading: Badge(isLabelVisible: fresh, child: const AppIcon('support', size: 30)),
        title: admin
            ? PlanName('${t['from']}', '${t['name']} · ${t['type']}')
            : Text('${t['type']}'),
        subtitle: Text('${t['lastText']}', maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: Text('${ticketStatus[t['status']] ?? ''}\n${ticketTime(t['lastAt'])}',
            textAlign: TextAlign.end, style: const TextStyle(color: muted, fontSize: 11)),
        onTap: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => TicketScreen(ticket: ticket.reference, admin: admin))),
      ),
    );
  }
}

class TicketScreen extends StatefulWidget {
  final DocumentReference<Map<String, dynamic>> ticket;
  final bool admin;
  const TicketScreen({super.key, required this.ticket, required this.admin});
  @override
  State<TicketScreen> createState() => _TicketScreenState();
}

class _TicketScreenState extends State<TicketScreen> {
  final input = TextEditingController();
  late final info = widget.ticket.snapshots();
  late final messages = widget.ticket.collection('messages').orderBy('at').snapshots();

  @override
  void initState() {
    super.initState();
    if (!widget.admin) widget.ticket.update({'userUnread': false}).ignore();
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> send() async {
    final text = input.text.trim();
    if (text.isEmpty) return;
    input.clear();
    await guard(context, () async {
      await widget.ticket
          .collection('messages')
          .add({'uid': uid, 'text': text, 'at': FieldValue.serverTimestamp()});
      await widget.ticket.update({
        'lastText': text,
        'lastAt': FieldValue.serverTimestamp(),
        'status': widget.admin ? 'answered' : 'open',
        'userUnread': widget.admin,
      });
    });
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: info,
        builder: (context, head) {
          final t = head.data?.data();
          // الرد وصل والمحادثة محلولة: نحيدو التنبيه
          if (!widget.admin && t?['userUnread'] == true) {
            widget.ticket.update({'userUnread': false}).ignore();
          }
          final closed = t?['status'] == 'closed';
          return Scaffold(
            appBar: brandBar(actions: [
              if (!closed)
                TextButton(
                    onPressed: () =>
                        guard(context, () => widget.ticket.update({'status': 'closed'})),
                    child: const Text('تسالا المشكل')),
            ]),
            body: Column(children: [
              if (t != null)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text('${t['type']} · ${ticketStatus[t['status']] ?? ''}',
                      style: const TextStyle(color: muted)),
                ),
              Expanded(
                child: StreamBuilder(
                  stream: messages,
                  builder: (context, snap) {
                    if (snap.hasError) return Center(child: Text('${snap.error}'));
                    final docs = (snap.data?.docs ?? []).reversed.toList();
                    return ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.all(12),
                      itemCount: docs.length,
                      itemBuilder: (context, i) {
                        final m = docs[i].data();
                        final mine = m['uid'] == uid;
                        final fromSupport = t != null && m['uid'] != t['from'];
                        return Align(
                          alignment: mine
                              ? AlignmentDirectional.centerStart
                              : AlignmentDirectional.centerEnd,
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(12),
                            constraints: const BoxConstraints(maxWidth: 320),
                            decoration: BoxDecoration(
                                color: mine ? purple : panel,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: line)),
                            child:
                                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              if (fromSupport)
                                const Text('الدعم',
                                    style: TextStyle(color: cyan, fontWeight: FontWeight.w800)),
                              Text('${m['text']}'),
                              Text(ticketTime(m['at']),
                                  style: const TextStyle(color: muted, fontSize: 10)),
                            ]),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Row(children: [
                    Expanded(
                        child: TextField(
                            controller: input,
                            maxLength: 500,
                            minLines: 1,
                            maxLines: 4,
                            decoration: const InputDecoration(
                                hintText: 'كتب رسالتك', counterText: ''))),
                    IconButton(onPressed: send, icon: const AppIcon('send', size: 28)),
                  ]),
                ),
              ),
            ]),
          );
        },
      );
}
