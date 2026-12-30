import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'chat.dart';
import 'data.dart';
import 'plans.dart';
import 'support.dart';
import 'tournaments.dart';
import 'ui.dart';

class Notice {
  final String icon;
  final String title;
  final String body;
  final Timestamp at;
  final void Function(BuildContext context) open;
  Notice(this.icon, this.title, this.body, Object? at, this.open)
      : at = at is Timestamp ? at : Timestamp(0, 0);
}

typedef Snap = QuerySnapshot<Map<String, dynamic>>;

/// كيجمع الإشعارات من المعطيات لي كاينة، بلا سيرفر
class NotifyCenter {
  final ValueChanged<int> go;
  NotifyCenter(this.go);

  final items = ValueNotifier<List<Notice>>([]);
  final seen = ValueNotifier<Timestamp?>(null);
  final _parts = <String, List<Notice>>{};
  final _subs = <String, StreamSubscription>{};
  String? _squad;

  void _put(String key, List<Notice> list) {
    _parts[key] = list;
    items.value = _parts.values.expand((x) => x).toList()..sort((a, b) => b.at.compareTo(a.at));
  }

  void _listen<T>(String key, Stream<T> stream, void Function(T) onData) {
    _subs[key]?.cancel();
    _subs[key] = stream.listen(onData, onError: (_) {});
  }

  void _toSquad(BuildContext context) {
    Navigator.pop(context);
    go(2);
  }

  void start() {
    _listen('seen', db.doc('users/$uid').snapshots(),
        (d) => seen.value = d.data()?['notifSeen'] as Timestamp?);

    _listen<Snap>('invites', db.collection('invites').where('to', isEqualTo: uid).snapshots(), (s) {
      _put('invites', [
        for (final d in s.docs)
          Notice('join', 'دعوة لسكواد', 'وصلاتك دعوة، دخل شوفها', d.data()['at'], _toSquad)
      ]);
    });

    _listen<Snap>('dms', db.collection('dms').where('members', arrayContains: uid).snapshots(), (s) {
      final list = <Notice>[];
      for (final d in s.docs) {
        final r = d.data();
        final read = (r['seen'] as Map?)?[uid] as Timestamp?;
        final last = r['lastAt'] as Timestamp?;
        if (last == null || r['lastBy'] == uid || (read != null && read.compareTo(last) >= 0)) {
          continue;
        }
        final other = (r['members'] as List).firstWhere((m) => m != uid, orElse: () => uid);
        final names = r['names'] as Map;
        list.add(Notice('chat', 'رسالة من ${names[other]}', '${r['lastText']}', last, (context) {
          Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => ChatScreen(
                      squadRef: d.reference,
                      name: '${names[uid]}',
                      title: '${names[other]}',
                      dm: true)));
        }));
      }
      _put('dms', list);
    });

    _listen<Snap>('tickets', db.collection('tickets').where('from', isEqualTo: uid).snapshots(),
        (s) {
      _put('tickets', [
        for (final d in s.docs)
          if (d.data()['userUnread'] == true)
            Notice('support', 'رد من الدعم', '${d.data()['lastText']}', d.data()['lastAt'],
                (context) {
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => TicketScreen(ticket: d.reference, admin: false)));
            })
      ]);
    });

    _listen('news', db.doc('config/announcement').snapshots(), (d) {
      final text = d.data()?['text'] as String? ?? '';
      _put('news', [
        if (text.isNotEmpty) Notice('fire', 'إعلان من الإدارة', text, d.data()?['at'], (_) {})
      ]);
    });

    _listen('plan', db.doc('plans/$uid').snapshots(), (d) {
      _put('plan', [
        if (d.data() != null)
          Notice('crown', 'اشتراكك تفعل', 'خطة ${'${d.data()!['plan']}'.toUpperCase()}',
              d.data()!['at'], (context) {
            Navigator.push(context, MaterialPageRoute(builder: (_) => const PlansScreen()));
          })
      ]);
    });

    _listen<Snap>(
        'squad',
        db.collection('squads').where('members', arrayContains: uid).limit(1).snapshots(), (s) {
      final squad = s.docs.isEmpty ? null : s.docs.first;
      final key = squad == null ? null : '${squad.id}/${squad['leaderId'] == uid}';
      if (key == _squad) return;
      _squad = key;
      for (final k in ['requests', 'events', 'tours']) {
        _subs.remove(k)?.cancel();
        _put(k, []);
      }
      _tournaments(squad?.id);
      if (squad == null) return;
      if (squad['leaderId'] == uid) {
        _listen<Snap>('requests', squad.reference.collection('requests').snapshots(), (r) {
          _put('requests', [
            for (final d in r.docs)
              Notice('squad', 'طلب انضمام', '${d.data()['name']} بغا يدخل للسكواد',
                  d.data()['at'], _toSquad)
          ]);
        });
      }
      _listen<Snap>('events', squad.reference.collection('events').orderBy('at').snapshots(), (e) {
        final now = DateTime.now();
        _put('events', [
          for (final d in e.docs)
            if (_soon((d.data()['at'] as Timestamp).toDate(), now))
              Notice(
                  'calendar',
                  'موعد قريب: ${d.data()['title']}',
                  when((d.data()['at'] as Timestamp).toDate()),
                  // كيبان جديد 24 ساعة قبل الموعد
                  Timestamp.fromDate((d.data()['at'] as Timestamp)
                      .toDate()
                      .subtract(const Duration(hours: 24))),
                  _toSquad)
        ]);
      });
    });
  }

  static bool _soon(DateTime at, DateTime now) =>
      at.isAfter(now) && at.difference(now).inHours < 24;

  void _tournaments(String? squadId) {
    _listen<Snap>('tours',
        db.collection('tournaments').orderBy('at', descending: true).limit(5).snapshots(),
        (s) async {
      final list = <Notice>[];
      for (final d in s.docs) {
        final t = d.data();
        if (t['status'] == 'done') continue;
        void open(BuildContext context) => Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => TournamentScreen(tournament: d.reference, admin: false)));
        if (t['status'] == 'open' && t['createdAt'] != null) {
          list.add(Notice('trophy', 'بطولة جديدة', '${t['title']}', t['createdAt'], open));
        }
        if (squadId == null) continue;
        try {
          final room =
              await d.reference.collection('teams').doc(squadId).collection('secret').doc('room').get();
          if (room.exists) {
            list.add(Notice('key', 'وصلات معلومات الروم', '${t['title']}', room.data()?['at'], open));
          }
        } on FirebaseException catch (_) {}
      }
      _put('tours', list);
    });
  }

  int unread() =>
      items.value.where((n) => seen.value == null || n.at.compareTo(seen.value!) > 0).length;

  void markSeen() =>
      db.doc('users/$uid').update({'notifSeen': Timestamp.now()}).ignore();

  void dispose() {
    for (final s in _subs.values) {
      s.cancel();
    }
    items.dispose();
    seen.dispose();
  }
}

/// أيقونة الجرس
class NotifyBell extends StatefulWidget {
  final ValueChanged<int> go;
  const NotifyBell({super.key, required this.go});
  @override
  State<NotifyBell> createState() => _NotifyBellState();
}

class _NotifyBellState extends State<NotifyBell> {
  late final center = NotifyCenter(widget.go)..start();

  @override
  void initState() {
    super.initState();
    center;
  }

  @override
  void dispose() {
    center.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'الإشعارات',
        onPressed: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => NotificationsScreen(center: center))),
        icon: ListenableBuilder(
          listenable: Listenable.merge([center.items, center.seen]),
          builder: (context, _) {
            final count = center.unread();
            return Badge(
                isLabelVisible: count > 0,
                label: Text('$count'),
                child: const AppIcon('bell', size: 30));
          },
        ),
      );
}

class NotificationsScreen extends StatefulWidget {
  final NotifyCenter center;
  const NotificationsScreen({super.key, required this.center});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  /// باش الجداد يبقاو ملونين حتى تخرج
  late final before = widget.center.seen.value;

  @override
  void initState() {
    super.initState();
    before;
    widget.center.markSeen();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: brandBar(),
        body: ValueListenableBuilder(
          valueListenable: widget.center.items,
          builder: (context, list, _) => ListView(padding: const EdgeInsets.all(12), children: [
            const Text('الإشعارات',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
            const SizedBox(height: 12),
            if (list.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 80),
                child: Column(children: [
                  AppIcon('bell', size: 72),
                  SizedBox(height: 12),
                  Text('ما كاين حتى إشعار', style: TextStyle(color: muted)),
                ]),
              ),
            for (final n in list)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration:
                    cardBox(before == null || n.at.compareTo(before!) > 0 ? cyan : line),
                child: ListTile(
                  leading: IconTile(n.icon, size: 46),
                  title: Text(n.title, style: const TextStyle(fontWeight: FontWeight.w900)),
                  subtitle: Text(n.body, maxLines: 2, overflow: TextOverflow.ellipsis),
                  trailing: n.at.seconds == 0
                      ? null
                      : Text(ticketTime(n.at),
                          style: const TextStyle(color: muted, fontSize: 11)),
                  onTap: () => n.open(context),
                ),
              ),
          ]),
        ),
      );
}
