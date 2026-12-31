import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'avatar.dart';
import 'data.dart';
import 'perks.dart';
import 'player.dart';
import 'social.dart';
import 'ui.dart';

typedef Room = DocumentReference<Map<String, dynamic>>;
typedef Msg = QueryDocumentSnapshot<Map<String, dynamic>>;

const quickReplies = ['جاهز ✅', 'يالله ندخلو 🎮', '5 دقايق ⏱️', 'شكون كاين؟', 'GG 🔥'];
const emojis = ['😂', '🔥', '👍', '❤️', '💪', '😮', '😢', '🎯', '🏆', '👀'];
const reactionSet = ['👍', '❤️', '😂', '🔥', '😮'];

String clock(Timestamp t) {
  final d = t.toDate();
  return '${d.hour}:${d.minute.toString().padLeft(2, '0')}';
}

String day(Timestamp t) {
  final d = t.toDate(), now = DateTime.now();
  final diff = DateTime(now.year, now.month, now.day)
      .difference(DateTime(d.year, d.month, d.day))
      .inDays;
  if (diff == 0) return 'اليوم';
  if (diff == 1) return 'البارح';
  return '${d.day}/${d.month}/${d.year}';
}

/// كيحل دردشة خاصة مع لاعب (كيصايبها يلا ما كانتش)
Future<void> openPrivateChat(
    BuildContext context, String other, String otherName, String myName) async {
  final navigator = Navigator.of(context);
  await guard(context, () async {
    final ids = [uid, other]..sort();
    final room = db.collection('dms').doc(ids.join('_'));
    if (!(await room.get()).exists) {
      await room.set({
        'members': ids,
        'names': {uid: myName, other: otherName},
        'lastText': '',
        'lastBy': uid,
        'lastAt': Timestamp.now(),
        'seen': <String, dynamic>{},
      });
    }
    await navigator.push(MaterialPageRoute(
        builder: (_) => ChatScreen(squadRef: room, name: myName, title: otherName, dm: true)));
  });
}

/// خلفية الدردشة: ألوان Squad Hub واللوغو
class ChatBackground extends StatelessWidget {
  final Widget child;
  const ChatBackground({super.key, required this.child});
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
            gradient: RadialGradient(
                center: Alignment.topRight,
                radius: 1.6,
                colors: [Color(0xFF241060), navy])),
        child: Stack(children: [
          const Center(
            child: IgnorePointer(
              child: Image(
                  image: AssetImage('assets/logo.png'),
                  width: 260,
                  height: 260,
                  opacity: AlwaysStoppedAnimation(.07)),
            ),
          ),
          Positioned.fill(child: child),
        ]),
      );
}

const chatBar = BoxDecoration(
    gradient: LinearGradient(colors: [Color(0xFF3B1791), Color(0xFF0B3A6E)]),
    border: Border(bottom: BorderSide(color: cyan, width: 1.5)));

class ChatScreen extends StatefulWidget {
  final Room squadRef;
  final String name;
  final String title;
  final bool dm;
  final bool canPin;
  const ChatScreen(
      {super.key,
      required this.squadRef,
      required this.name,
      this.title = 'دردشة السكواد',
      this.dm = false,
      this.canPin = false});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late final other = widget.dm
      ? widget.squadRef.id.split('_').firstWhere((x) => x != uid, orElse: () => uid)
      : null;
  late final otherStream = other == null ? null : db.doc('users/$other').snapshots();
  final scroll = ScrollController();
  bool away = false;
  late final messages = widget.squadRef.collection('messages');
  late final presence = widget.squadRef.collection('presence');
  late final stream = messages.orderBy('at', descending: true).limit(150).snapshots();
  late final people = presence.snapshots();
  late final pinned = messages.where('pinned', isEqualTo: true).limit(1).snapshots();
  final input = TextEditingController();
  final focus = FocusNode();
  StreamSubscription? reader;
  Timer? ticker;
  DateTime lastTyping = DateTime(2000);
  Msg? reply;
  Msg? editing;
  bool showEmojis = false;
  bool showingTyping = false;

  @override
  void initState() {
    super.initState();
    scroll.addListener(() {
      final far = scroll.offset > 400;
      if (far != away) setState(() => away = far);
    });
    // كل رسالة جديدة كتبان = تقرات
    reader = messages
        .orderBy('at', descending: true)
        .limit(1)
        .snapshots()
        .listen((_) => markRead(), onError: (_) {});
    ticker = Timer.periodic(const Duration(seconds: 3), (_) {
      // كنعاودو نرسمو غير يلا كان شي حد كيكتب
      if (mounted && showingTyping) setState(() {});
    });
  }

  @override
  void dispose() {
    reader?.cancel();
    ticker?.cancel();
    scroll.dispose();
    input.dispose();
    focus.dispose();
    super.dispose();
  }

  void markRead() {
    final now = Timestamp.now();
    presence
        .doc(uid)
        .set({'name': widget.name, 'readAt': now}, SetOptions(merge: true)).catchError((_) {});
    if (widget.dm) widget.squadRef.update({'seen.$uid': now}).catchError((_) {});
  }

  void typing(String value) {
    if (value.isEmpty || DateTime.now().difference(lastTyping).inSeconds < 3) return;
    lastTyping = DateTime.now();
    presence.doc(uid).set(
        {'name': widget.name, 'typingAt': Timestamp.now()},
        SetOptions(merge: true)).catchError((_) {});
  }

  void send([String? quick]) {
    final text = (quick ?? input.text).trim();
    if (text.isEmpty) return;
    final edited = quick == null ? editing : null;
    final answered = reply;
    final limit = messageLimits[Perks.of(uid)]!;
    if (editing == null && Perks.usedToday >= limit) {
      toast(context, 'وصلتي لـ $limit رسالة اليوم. رجع غدا ولا بدل الخطة');
      return;
    }
    if (quick == null) input.clear();
    setState(() {
      reply = null;
      editing = null;
    });
    guard(context, () async {
      if (edited != null) {
        await edited.reference.update({'text': text, 'edited': true});
        return;
      }
      final now = Timestamp.now();
      await sendMessage(context, widget.squadRef, {
        'uid': uid,
        'name': widget.name,
        'text': text,
        'at': now,
        if (answered != null)
          'reply': {'name': answered['name'], 'text': answered['text']},
      });
      await presence
          .doc(uid)
          .set({'typingAt': Timestamp(0, 0)}, SetOptions(merge: true));
      if (widget.dm) {
        await widget.squadRef.update({'lastText': text, 'lastBy': uid, 'lastAt': now});
      }
    });
  }

  Future<void> shareId() => guard(context, () async {
        final me = await db.doc('users/$uid').get();
        send('🎮 ID ديالي: ${me.data()?['gameId']}');
      });

  void react(Msg m, String emoji) {
    final mine = (m.data()['reactions'] as Map?)?[uid];
    guard(
        context,
        () => m.reference
            .update({'reactions.$uid': mine == emoji ? FieldValue.delete() : emoji}));
  }

  Future<void> actions(Msg m) async {
    final mine = m['uid'] == uid;
    final isPinned = m.data()['pinned'] == true;
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: panel,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                for (final e in reactionSet)
                  IconButton(
                      onPressed: () => Navigator.pop(context, e),
                      icon: Text(e, style: const TextStyle(fontSize: 28))),
              ]),
            ),
            for (final a in [
              ('reply', 'جاوب', Icons.reply),
              ('copy', 'نسخ', Icons.copy),
              if (mine) ('edit', 'تعديل', Icons.edit),
              if (widget.canPin) ('pin', isPinned ? 'حيد التثبيت' : 'ثبت', Icons.push_pin),
              if (mine) ('delete', 'مسح', Icons.delete),
              if (!mine) ('report', 'بلاغ', Icons.flag),
            ])
              ListTile(
                  leading: Icon(a.$3),
                  title: Text(a.$2),
                  onTap: () => Navigator.pop(context, a.$1)),
          ]),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    switch (choice) {
      case 'reply':
        setState(() {
          reply = m;
          editing = null;
        });
        focus.requestFocus();
      case 'copy':
        await Clipboard.setData(ClipboardData(text: '${m['text']}'));
      case 'edit':
        setState(() {
          editing = m;
          reply = null;
          input.text = '${m['text']}';
        });
        focus.requestFocus();
      case 'pin':
        await guard(context, () => m.reference.update({'pinned': !isPinned}));
      case 'delete':
        await guard(context, () => m.reference.delete());
      case 'report':
        await report(context, '${widget.squadRef.path}/messages/${m.id}',
            about: '${m['uid']}', text: '${m['text']}');
      default:
        react(m, choice);
    }
  }

  final faces = <String, Future<DocumentSnapshot<Map<String, dynamic>>>>{};

  Widget face(String id, String name) => FutureBuilder(
        future: faces.putIfAbsent(id, () => db.doc('users/$id').get()),
        builder: (context, snap) => Avatar(
            id: id,
            name: name,
            photo: snap.data?.data()?['photo'] as String?,
            frame: snap.data?.data()?['frame'] as String?,
            size: 32),
      );

  Widget bubble(Msg m, bool read) {
    final data = m.data();
    final mine = data['uid'] == uid;
    final answered = data['reply'] as Map?;
    final reactions = <String, int>{};
    for (final e in ((data['reactions'] as Map?) ?? {}).values) {
      reactions['$e'] = (reactions['$e'] ?? 0) + 1;
    }
    return Dismissible(
      key: ValueKey('swipe-${m.id}'),
      direction: DismissDirection.horizontal,
      dismissThresholds: const {
        DismissDirection.startToEnd: .25,
        DismissDirection.endToStart: .25
      },
      confirmDismiss: (_) async {
        setState(() {
          reply = m;
          editing = null;
        });
        focus.requestFocus();
        return false;
      },
      background: const Align(
          alignment: AlignmentDirectional.centerStart, child: Icon(Icons.reply, color: cyan)),
      secondaryBackground: const Align(
          alignment: AlignmentDirectional.centerEnd, child: Icon(Icons.reply, color: cyan)),
      child: Align(
      alignment: mine ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
      child: GestureDetector(
        onTap: () => actions(m),
        onLongPress: () => actions(m),
        onDoubleTap: () => react(m, '❤️'),
        child: Column(
          crossAxisAlignment: mine ? CrossAxisAlignment.start : CrossAxisAlignment.end,
          children: [
            Container(
              constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .72),
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                gradient: mine
                    ? const LinearGradient(colors: [purple, Color(0xFF127FC4)])
                    : null,
                color: mine ? null : panel,
                borderRadius: BorderRadiusDirectional.only(
                  topStart: const Radius.circular(20),
                  topEnd: const Radius.circular(20),
                  bottomStart: Radius.circular(mine ? 4 : 20),
                  bottomEnd: Radius.circular(mine ? 20 : 4),
                ),
                border: mine
                    ? null
                    : Border.all(
                        color: planColors[Perks.of('${data['uid']}')] ?? line, width: 1.2),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (!mine && !widget.dm)
                  PlanName('${data['uid']}', '${data['name']}',
                      style: const TextStyle(
                          color: cyan, fontSize: 12, fontWeight: FontWeight.w800)),
                if (answered != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                        color: Colors.black26, borderRadius: BorderRadius.circular(10)),
                    child: Text('${answered['name']}: ${answered['text']}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: Colors.white70)),
                  ),
                Text('${data['text']}', style: const TextStyle(fontSize: 15, height: 1.4)),
                Text(
                    '${clock(data['at'] as Timestamp)}'
                    '${data['edited'] == true ? ' · تعدلات' : ''}'
                    '${mine ? (read ? '  ✓✓' : '  ✓') : ''}',
                    style: const TextStyle(fontSize: 10, color: Colors.white60)),
              ]),
            ),
            if (reactions.isNotEmpty)
              Wrap(spacing: 4, children: [
                for (final r in reactions.entries)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration:
                        BoxDecoration(color: line, borderRadius: BorderRadius.circular(12)),
                    child: Text('${r.key} ${r.value}', style: const TextStyle(fontSize: 12)),
                  ),
              ]),
          ],
        ),
      ),
    ),
    );
  }

  Widget banner(IconData icon, String text, VoidCallback close) => ListTile(
        dense: true,
        tileColor: panel,
        leading: Icon(icon, color: cyan),
        title: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: IconButton(icon: const Icon(Icons.close), onPressed: close),
      );

  Widget messageList() => StreamBuilder(
        stream: people,
        builder: (context, peopleSnap) {
          final others = (peopleSnap.data?.docs ?? []).where((p) => p.id != uid).toList();
          final now = DateTime.now();
          final writing = others
              .where((p) {
                final t = p.data()['typingAt'] as Timestamp?;
                return t != null && now.difference(t.toDate()).inSeconds.abs() < 6;
              })
              .map((p) => '${p.data()['name']}')
              .toList();
          showingTyping = writing.isNotEmpty;
          return Column(children: [
            Expanded(
              child: StreamBuilder(
                stream: stream,
                builder: (context, snap) {
                  if (snap.hasError) return Center(child: Text('${snap.error}'));
                  if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                  final docs = snap.data!.docs;
                  if (docs.isEmpty) {
                    return Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const AppIcon('chat', size: 72),
                        const SizedBox(height: 8),
                        const Text('بدا الهدرة 👋'),
                        TextButton(
                            onPressed: () => send('سلام! جاهز نلعبو؟ 🎮'),
                            child: const Text('صيفط: سلام! جاهز نلعبو؟')),
                      ]),
                    );
                  }
                  return ListView.builder(
                    controller: scroll,
                    reverse: true,
                    padding: const EdgeInsets.all(10),
                    itemCount: docs.length,
                    itemBuilder: (context, i) {
                      final m = docs[i];
                      final at = m['at'] as Timestamp;
                      final newDay =
                          i == docs.length - 1 || day(docs[i + 1]['at'] as Timestamp) != day(at);
                      final read = others.any((p) {
                        final r = p.data()['readAt'] as Timestamp?;
                        return r != null && r.compareTo(at) >= 0;
                      });
                      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        if (newDay)
                          Padding(
                            padding: const EdgeInsets.all(10),
                            child: Text(day(at),
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: muted, fontSize: 12)),
                          ),
                        if (widget.dm || m['uid'] == uid)
                          bubble(m, read)
                        else
                          Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Flexible(child: bubble(m, read)),
                                const SizedBox(width: 6),
                                face('${m['uid']}', '${m['name']}'),
                              ]),
                      ]);
                    },
                  );
                },
              ),
            ),
            if (writing.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(4),
                child: Text('${writing.join('، ')} كيكتب...',
                    style: const TextStyle(color: cyan, fontSize: 12)),
              ),
          ]);
        },
      );

  Widget chipRow(List<String> items, ValueChanged<String> onTap) => SizedBox(
        height: 44,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          children: [
            for (final i in items)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: ActionChip(label: Text(i), onPressed: () => onTap(i)),
              ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          flexibleSpace: Container(decoration: chatBar),
          title: StreamBuilder(
            stream: otherStream,
            builder: (context, snap) {
              final p = snap.data?.data();
              final status = !widget.dm
                  ? 'SQUAD HUB'
                  : p == null
                      ? ''
                      : isOnline(p['lastSeen'])
                          ? '🟢 متصل دابا'
                          : p['lastSeen'] == null
                              ? ''
                              : 'آخر ظهور ${lastSeen(p['lastSeen'])}';
              return InkWell(
                onTap: other == null ? null : () => openPlayer(context, other!, widget.name),
                child: Row(children: [
                  if (other == null)
                    const AppIcon('squad', size: 36)
                  else
                    Avatar(
                        id: other,
                        name: widget.title,
                        photo: p?['photo'] as String?,
                        frame: p?['frame'] as String?,
                        size: 40),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(widget.title,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                      Text(status, style: const TextStyle(fontSize: 11, color: cyan)),
                    ]),
                  ),
                ]),
              );
            },
          ),
          actions: [
            IconButton(
                tooltip: 'صيفط ID ديالي',
                icon: const AppIcon('controller', size: 28),
                onPressed: shareId),
          ],
        ),
        body: ChatBackground(
          child: SafeArea(
          child: Column(children: [
            StreamBuilder(
              stream: pinned,
              builder: (context, snap) {
                final docs = snap.data?.docs ?? [];
                if (docs.isEmpty) return const SizedBox();
                return ListTile(
                  dense: true,
                  tileColor: panel,
                  leading: const Icon(Icons.push_pin, color: cyan),
                  title: Text('${docs.first['text']}',
                      maxLines: 2, overflow: TextOverflow.ellipsis),
                );
              },
            ),
            Expanded(
              child: Stack(children: [
                messageList(),
                if (away)
                  Positioned(
                    bottom: 8,
                    left: 8,
                    child: FloatingActionButton.small(
                        heroTag: 'down',
                        backgroundColor: purple,
                        onPressed: () => scroll.animateTo(0,
                            duration: const Duration(milliseconds: 300), curve: Curves.easeOut),
                        child: const Icon(Icons.keyboard_arrow_down, color: Colors.white)),
                  ),
              ]),
            ),
            if (reply != null)
              banner(Icons.reply, '${reply!['name']}: ${reply!['text']}',
                  () => setState(() => reply = null)),
            if (editing != null)
              banner(Icons.edit, 'كتعدل الرسالة', () {
                input.clear();
                setState(() => editing = null);
              }),
            showEmojis
                ? chipRow(emojis, (e) => input.text += e)
                : chipRow(quickReplies, send),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(children: [
                IconButton(
                    onPressed: () => setState(() => showEmojis = !showEmojis),
                    icon: const Icon(Icons.emoji_emotions_outlined, color: cyan)),
                Expanded(
                  child: TextField(
                    controller: input,
                    focusNode: focus,
                    maxLength: 500,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onChanged: typing,
                    onSubmitted: (_) => send(),
                    decoration: const InputDecoration(hintText: 'كتب رسالة', counterText: ''),
                  ),
                ),
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: send,
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: brand),
                    child: const Icon(Icons.send_rounded, color: Colors.white),
                  ),
                ),
              ]),
            ),
          ]),
        ),
        ),
      );
}

/// لائحة المحادثات: السكواد + الخاص
class ChatList extends StatefulWidget {
  final String myName;
  final ValueChanged<int> go;
  const ChatList({super.key, required this.myName, required this.go});
  @override
  State<ChatList> createState() => _ChatListState();
}

class _ChatListState extends State<ChatList> {
  final squads = db.collection('squads').where('members', arrayContains: uid).limit(1).snapshots();
  final dms = db.collection('dms').where('members', arrayContains: uid).snapshots();

  String search = '';

  void open(Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: brandBar(),
        body: ChatBackground(
          child: ListView(padding: const EdgeInsets.all(8), children: [
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('الدردشة', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: TextField(
              onChanged: (v) => setState(() => search = v.trim().toLowerCase()),
              decoration: const InputDecoration(
                  prefixIcon:
                      Padding(padding: EdgeInsets.all(10), child: AppIcon('search', size: 20)),
                  hintText: 'قلب فالمحادثات'),
            ),
          ),
          StreamBuilder(
            stream: squads,
            builder: (context, snap) {
              final docs = snap.data?.docs ?? [];
              if (docs.isEmpty) {
                return Card(
                  child: ListTile(
                    leading: const AppIcon('squad', size: 36),
                    title: const Text('دردشة السكواد'),
                    subtitle: const Text('فتح سكواد ولا انضم لواحد'),
                    onTap: () => widget.go(2),
                  ),
                );
              }
              final squad = docs.first;
              return Container(
                decoration: heroBox(),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(12),
                  leading: Avatar(
                      name: '${squad['name']}',
                      photo: squad.data()['logo'] as String?,
                      size: 52),
                  title: Text('${squad['name']}',
                      style: const TextStyle(fontWeight: FontWeight.w900)),
                  trailing: const AppIcon('chat', size: 30),
                  subtitle: LastMessage(key: ValueKey(squad.id), room: squad.reference),
                  onTap: () => open(ChatScreen(
                      squadRef: squad.reference,
                      name: widget.myName,
                      title: '${squad['name']}',
                      canPin: squad['leaderId'] == uid)),
                ),
              );
            },
          ),
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('الرسائل الخاصة', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
          StreamBuilder(
            stream: dms,
            builder: (context, snap) {
              if (snap.hasError) return Center(child: Text('${snap.error}'));
              final docs = [...?snap.data?.docs]
                ..sort((a, b) => (b['lastAt'] as Timestamp).compareTo(a['lastAt'] as Timestamp));
              docs.removeWhere(
                  (d) => !'${(d['names'] as Map).values.join(' ')}'.toLowerCase().contains(search));
              if (docs.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text('ضغط "راسل" فشي إعلان باش تبدا محادثة',
                      style: TextStyle(color: muted)),
                );
              }
              return Column(children: [
                for (final room in docs) row(room),
              ]);
            },
          ),
        ]),
        ),
      );

  Widget row(Msg room) {
    final other = (room['members'] as List).firstWhere((m) => m != uid, orElse: () => uid);
    final name = '${(room['names'] as Map)[other]}';
    final seen = (room.data()['seen'] as Map?)?[uid] as Timestamp?;
    final unread = room['lastBy'] != uid &&
        (seen == null || seen.compareTo(room['lastAt'] as Timestamp) < 0);
    return Card(
      child: ListTile(
        leading: Stack(alignment: Alignment.bottomLeft, children: [
          UserAvatar(key: ValueKey(other), id: '$other', name: name, size: 50),
          OnlineMark(key: ValueKey('on-$other'), id: '$other'),
        ]),
        title: PlanName('$other', name, style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text('${room['lastText']}', maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: unread
            ? const CircleAvatar(radius: 6, backgroundColor: cyan)
            : Text(clock(room['lastAt'] as Timestamp),
                style: const TextStyle(color: muted, fontSize: 11)),
        onTap: () => open(ChatScreen(
            squadRef: room.reference, name: widget.myName, title: name, dm: true)),
      ),
    );
  }
}

/// آخر رسالة فدردشة السكواد
class LastMessage extends StatefulWidget {
  final Room room;
  const LastMessage({super.key, required this.room});
  @override
  State<LastMessage> createState() => _LastMessageState();
}

class _LastMessageState extends State<LastMessage> {
  late final stream =
      widget.room.collection('messages').orderBy('at', descending: true).limit(1).snapshots();

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: stream,
        builder: (context, snap) {
          final docs = snap.data?.docs ?? [];
          return Text(
              docs.isEmpty ? 'دردشة السكواد' : '${docs.first['name']}: ${docs.first['text']}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: muted));
        },
      );
}

class OnlineMark extends StatefulWidget {
  final String id;
  const OnlineMark({super.key, required this.id});
  @override
  State<OnlineMark> createState() => _OnlineMarkState();
}

class _OnlineMarkState extends State<OnlineMark> {
  late final stream = db.doc('users/${widget.id}').snapshots();

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: stream,
        builder: (context, snap) => isOnline(snap.data?.data()?['lastSeen'])
            ? const Icon(Icons.circle, size: 15, color: Color(0xFF3DFF8B))
            : const SizedBox(),
      );
}
