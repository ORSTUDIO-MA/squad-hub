import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data.dart';
import 'pick.dart';
import 'ui.dart';

typedef Doc = DocumentSnapshot<Map<String, dynamic>>;
typedef DocRef = DocumentReference<Map<String, dynamic>>;

const tourStatus = {'open': 'التسجيل مفتوح', 'closed': 'التسجيل تسد', 'done': 'تسالات'};
const statusColors = {'open': Color(0xFF3DFF8B), 'closed': Color(0xFFFFC83D), 'done': muted};
const maps = ['Bermuda', 'Purgatory', 'Kalahari', 'Alpine', 'NeXTerra'];

const defaultRules = '''1. ممنوع الهاك ولا أي برنامج غش.
2. خاص السكواد يدخل للروم 10 دقايق قبل الوقت.
3. ممنوع تشارك ID الروم ولا الكود مع شي حد.
4. كل لاعب يدخل بالحساب لي مسجل بيه.
5. ممنوع السب والإزعاج.
6. القرار ديال المنظم هو النهائي.''';

String when(DateTime d) =>
    '${d.day}/${d.month} · ${d.hour}:${d.minute.toString().padLeft(2, '0')}';

String field(Map<String, dynamic> t, String key) => '${t[key] ?? ''}';

class StatusPill extends StatelessWidget {
  final String status;
  const StatusPill(this.status, {super.key});
  @override
  Widget build(BuildContext context) {
    final color = statusColors[status] ?? muted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
          color: color.withOpacity(.15),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color)),
      child: Text(tourStatus[status] ?? '',
          style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w800)),
    );
  }
}

/// لائحة البطولات
class TournamentsScreen extends StatefulWidget {
  final bool admin;
  const TournamentsScreen({super.key, this.admin = false});
  @override
  State<TournamentsScreen> createState() => _TournamentsScreenState();
}

class _TournamentsScreenState extends State<TournamentsScreen> {
  final stream =
      db.collection('tournaments').orderBy('at', descending: true).limit(30).snapshots();

  Widget card(Doc d) {
    final t = d.data()!;
    final at = (t['at'] as Timestamp).toDate();
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: heroBox(),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => TournamentScreen(tournament: d.reference, admin: widget.admin))),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const IconTile('trophy', size: 56),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(field(t, 'title'),
                        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 4),
                    StatusPill(field(t, 'status')),
                  ]),
                ),
              ]),
              const SizedBox(height: 12),
              Wrap(spacing: 14, runSpacing: 8, children: [
                for (final item in [
                  ('calendar', when(at)),
                  ('tactics', field(t, 'mode')),
                  if (field(t, 'map').isNotEmpty) ('map', field(t, 'map')),
                  ('squad', '${t['slots']} سكواد'),
                ])
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    AppIcon(item.$1, size: 20),
                    const SizedBox(width: 5),
                    Text(item.$2),
                  ]),
              ]),
              if (field(t, 'winner').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text('🏆 الفائز: ${field(t, 'winner')}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w900, color: Color(0xFFFFC83D))),
                ),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: brandBar(),
        floatingActionButton: widget.admin
            ? FloatingActionButton.extended(
                onPressed: () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => const TournamentEditor())),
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
            return ListView(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
                children: [for (final d in docs) card(d)]);
          },
        ),
      );
}

/// الأدمين: صايب ولا عدل بطولة
class TournamentEditor extends StatefulWidget {
  final Doc? tournament;
  const TournamentEditor({super.key, this.tournament});
  @override
  State<TournamentEditor> createState() => _TournamentEditorState();
}

class _TournamentEditorState extends State<TournamentEditor> {
  late final old = widget.tournament?.data();
  late final title = TextEditingController(text: old?['title'] as String? ?? '');
  late final info = TextEditingController(text: old?['info'] as String? ?? '');
  late final rules = TextEditingController(text: old?['rules'] as String? ?? '');
  late final prize = TextEditingController(text: old?['prize'] as String? ?? '');
  late String mode = old?['mode'] as String? ?? modes.first;
  late String map = old?['map'] as String? ?? maps.first;
  late int slots = (old?['slots'] as num?)?.toInt() ?? 12;
  late DateTime? at = (old?['at'] as Timestamp?)?.toDate();

  @override
  void dispose() {
    title.dispose();
    info.dispose();
    rules.dispose();
    prize.dispose();
    super.dispose();
  }

  Future<void> pickTime() async {
    final now = DateTime.now();
    final day = await showDatePicker(
        context: context,
        initialDate: at != null && at!.isAfter(now) ? at : now,
        firstDate: now,
        lastDate: now.add(const Duration(days: 180)));
    if (day == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.now());
    if (time == null || !mounted) return;
    setState(() => at = DateTime(day.year, day.month, day.day, time.hour, time.minute));
  }

  Future<void> save() async {
    if (title.text.trim().isEmpty || at == null) {
      toast(context, 'كتب السمية واختار الوقت');
      return;
    }
    final navigator = Navigator.of(context);
    final data = {
      'title': title.text.trim(),
      'info': info.text.trim(),
      'rules': rules.text.trim(),
      'prize': prize.text.trim(),
      'mode': mode,
      'map': map,
      'slots': slots,
      'at': Timestamp.fromDate(at!),
    };
    await guard(context, () async {
      if (widget.tournament == null) {
        await db.collection('tournaments').add({
          ...data,
          'status': 'open',
          'winner': '',
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else {
        await widget.tournament!.reference.update(data);
      }
      navigator.pop();
    });
  }

  Widget input(TextEditingController c, String label, int max, [int lines = 1]) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TextField(
            controller: c,
            maxLength: max,
            minLines: lines,
            maxLines: lines == 1 ? 1 : lines + 8,
            decoration: InputDecoration(labelText: label, alignLabelWithHint: true)),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: brandBar(),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          input(title, 'سمية البطولة', 40),
          Choices(
              title: 'المود',
              icon: 'tactics',
              items: modes,
              value: mode,
              onChanged: (v) => setState(() => mode = v)),
          Choices(
              title: 'الخريطة',
              icon: 'map',
              items: maps,
              value: map,
              onChanged: (v) => setState(() => map = v)),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final n in const [4, 8, 12, 16, 24, 32])
              ChoiceChip(
                  label: Text('$n سكواد'),
                  selected: slots == n,
                  onSelected: (_) => setState(() => slots = n)),
          ]),
          const SizedBox(height: 12),
          OutlinedButton.icon(
              onPressed: pickTime,
              icon: const AppIcon('calendar', size: 22),
              label: Text(at == null ? 'اختار الوقت' : when(at!))),
          const SizedBox(height: 16),
          input(info, 'وصف البطولة', 300, 3),
          input(prize, 'الجائزة (اختياري)', 100),
          input(rules, 'القوانين', 2000, 6),
          TextButton.icon(
              onPressed: () => setState(() => rules.text = defaultRules),
              icon: const AppIcon('rules', size: 20),
              label: const Text('استعمل قوانين جاهزة')),
          const SizedBox(height: 8),
          GradientButton(label: 'حفظ', icon: 'save', onPressed: save),
        ]),
      );
}

/// صفحة البطولة
class TournamentScreen extends StatefulWidget {
  final DocRef tournament;
  final bool admin;
  const TournamentScreen({super.key, required this.tournament, required this.admin});
  @override
  State<TournamentScreen> createState() => _TournamentScreenState();
}

class _TournamentScreenState extends State<TournamentScreen> {
  late final teams = widget.tournament.collection('teams');
  late final info = widget.tournament.snapshots();
  late final registered = teams.snapshots();
  final mine = db.collection('squads').where('members', arrayContains: uid).limit(1).snapshots();

  Future<void> manage(String action, Doc t) async {
    final ref = widget.tournament;
    if (action == 'edit') {
      await Navigator.push(
          context, MaterialPageRoute(builder: (_) => TournamentEditor(tournament: t)));
    } else if (action == 'winner') {
      await guard(context, () async {
        final list = await teams.get();
        if (!mounted) return;
        if (list.docs.isEmpty) {
          toast(context, 'ما كاين حتى سكواد مسجل');
          return;
        }
        final win = await showDialog<QueryDocumentSnapshot<Map<String, dynamic>>>(
          context: context,
          builder: (context) => SimpleDialog(title: const Text('شكون ربح؟'), children: [
            for (final d in list.docs)
              SimpleDialogOption(
                  onPressed: () => Navigator.pop(context, d),
                  child: Text('[${d['tag']}] ${d['name']}')),
          ]),
        );
        if (win == null) return;
        await ref.update({'winner': win['name'], 'winnerId': win.id, 'status': 'done'});
      });
    } else if (action == 'delete') {
      final navigator = Navigator.of(context);
      await guard(context, () async {
        await ref.delete();
        navigator.pop();
      });
    } else {
      await guard(context, () => ref.update({'status': action}));
    }
  }

  Widget detail(String icon, String title, String value) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: cardBox(),
        child: ListTile(
          leading: AppIcon(icon, size: 34),
          title: Text(title, style: const TextStyle(color: muted, fontSize: 12)),
          subtitle: Text(value,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        ),
      );

  Widget overview(Map<String, dynamic> t, List<Doc> list) {
    final slots = (t['slots'] as num).toInt();
    return ListView(padding: const EdgeInsets.all(12), children: [
      Container(
        padding: const EdgeInsets.all(20),
        decoration: heroBox(),
        child: Column(children: [
          const AppIcon('trophy', size: 96),
          const SizedBox(height: 8),
          Text(field(t, 'title'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          StatusPill(field(t, 'status')),
          if (field(t, 'info').isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(field(t, 'info'),
                  textAlign: TextAlign.center, style: const TextStyle(height: 1.5)),
            ),
          const SizedBox(height: 14),
          LinearProgressIndicator(
              value: (list.length / slots).clamp(0, 1).toDouble(),
              minHeight: 10,
              borderRadius: BorderRadius.circular(10),
              color: cyan),
          const SizedBox(height: 4),
          Text('${list.length} / $slots سكواد', style: const TextStyle(color: muted)),
        ]),
      ),
      const SizedBox(height: 12),
      signUp(t, list),
      const SizedBox(height: 12),
      if (field(t, 'winner').isNotEmpty) detail('trophy', 'الفائز', field(t, 'winner')),
      detail('calendar', 'الوقت', when((t['at'] as Timestamp).toDate())),
      detail('tactics', 'المود', field(t, 'mode')),
      if (field(t, 'map').isNotEmpty) detail('map', 'الخريطة', field(t, 'map')),
      if (field(t, 'prize').isNotEmpty) detail('gift', 'الجائزة', field(t, 'prize')),
    ]);
  }

  Widget signUp(Map<String, dynamic> t, List<Doc> list) => StreamBuilder(
        stream: mine,
        builder: (context, snap) {
          final docs = snap.data?.docs ?? [];
          final open = t['status'] == 'open';
          Widget note(String text) =>
              Text(text, textAlign: TextAlign.center, style: const TextStyle(color: muted));
          if (docs.isEmpty) return note('خاصك سكواد باش تشارك');
          final squad = docs.first;
          final leader = squad['leaderId'] == uid;
          if (list.any((r) => r.id == squad.id)) {
            return Column(children: [
              const Text('✅ السكواد ديالك مسجل', style: TextStyle(fontWeight: FontWeight.w800)),
              if (leader && open)
                TextButton(
                    onPressed: () => guard(context, () => teams.doc(squad.id).delete()),
                    child: const Text('انسحب من البطولة')),
            ]);
          }
          if (!open) return note('التسجيل تسد');
          if (list.length >= (t['slots'] as num)) return note('البلايص عمرو');
          if (!leader) return note('القائد هو اللي كيسجل السكواد');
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
      );

  Widget rulesTab(Map<String, dynamic> t) {
    final text = field(t, 'rules');
    return ListView(padding: const EdgeInsets.all(12), children: [
      const Center(child: AppIcon('rules', size: 72)),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: cardBox(purple),
        child: Text(text.isEmpty ? 'مازال ما تكتبو القوانين' : text,
            style: const TextStyle(fontSize: 15, height: 1.9)),
      ),
    ]);
  }

  Widget teamsTab(List<Doc> list) => list.isEmpty
      ? const Center(child: Text('مازال حتى سكواد ما تسجل'))
      : ListView(padding: const EdgeInsets.all(12), children: [
          for (var i = 0; i < list.length; i++)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: cardBox(),
              child: ListTile(
                leading: CircleAvatar(backgroundColor: purple, child: Text('${i + 1}')),
                title: Text('[${list[i]['tag']}] ${list[i]['name']}',
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                trailing: widget.admin
                    ? IconButton(
                        icon: const AppIcon('delete'),
                        onPressed: () => guard(context, () => list[i].reference.delete()))
                    : const AppIcon('squad'),
              ),
            ),
        ]);

  Widget roomTab(List<Doc> list) {
    if (widget.admin) {
      return RoomForm(key: ValueKey(list.map((d) => d.id).join(',')), teams: list);
    }
    return StreamBuilder(
      stream: mine,
      builder: (context, snap) {
        final docs = snap.data?.docs ?? [];
        if (docs.isEmpty || !list.any((r) => r.id == docs.first.id)) {
          return const Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
            AppIcon('lock', size: 72),
            SizedBox(height: 12),
            Text('معلومات الروم كيشوفوها غير السكوادات المسجلة'),
          ]));
        }
        return RoomInfo(key: ValueKey(docs.first.id), team: teams.doc(docs.first.id));
      },
    );
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: info,
        builder: (context, snap) {
          final doc = snap.data;
          final t = doc?.data();
          if (t == null) {
            return Scaffold(
                appBar: brandBar(),
                body: Center(
                    child: snap.hasData
                        ? const Text('هاد البطولة تمسحات')
                        : const CircularProgressIndicator()));
          }
          return DefaultTabController(
            length: 4,
            child: Scaffold(
              appBar: AppBar(
                title: Text(field(t, 'title')),
                actions: [
                  if (widget.admin)
                    PopupMenuButton<String>(
                      onSelected: (a) => manage(a, doc!),
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('تعديل البطولة')),
                        PopupMenuItem(value: 'open', child: Text('حل التسجيل')),
                        PopupMenuItem(value: 'closed', child: Text('سد التسجيل')),
                        PopupMenuItem(value: 'winner', child: Text('حدد الفائز')),
                        PopupMenuItem(value: 'delete', child: Text('مسح البطولة')),
                      ],
                    ),
                ],
                bottom: const TabBar(tabs: [
                  Tab(icon: AppIcon('trophy'), text: 'البطولة'),
                  Tab(icon: AppIcon('rules'), text: 'القوانين'),
                  Tab(icon: AppIcon('squad'), text: 'السكوادات'),
                  Tab(icon: AppIcon('key'), text: 'الروم'),
                ]),
              ),
              body: StreamBuilder(
                stream: registered,
                builder: (context, teamSnap) {
                  final list = <Doc>[...?teamSnap.data?.docs];
                  return TabBarView(
                      children: [overview(t, list), rulesTab(t), teamsTab(list), roomTab(list)]);
                },
              ),
            ),
          );
        },
      );
}

/// الأدمين: ID الروم والكود
class RoomForm extends StatefulWidget {
  final List<Doc> teams;
  const RoomForm({super.key, required this.teams});
  @override
  State<RoomForm> createState() => _RoomFormState();
}

class _RoomFormState extends State<RoomForm> {
  final id = TextEditingController();
  final code = TextEditingController();

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (widget.teams.isEmpty) return;
    try {
      final d = await widget.teams.first.reference.collection('secret').doc('room').get();
      if (!mounted || id.text.isNotEmpty || code.text.isNotEmpty) return;
      id.text = d.data()?['id'] as String? ?? '';
      code.text = d.data()?['code'] as String? ?? '';
    } on FirebaseException catch (_) {}
  }

  @override
  void dispose() {
    id.dispose();
    code.dispose();
    super.dispose();
  }

  Future<void> send() async {
    if (id.text.trim().isEmpty || code.text.trim().isEmpty) {
      toast(context, 'كتب ID الروم والكود');
      return;
    }
    await guard(context, () async {
      final batch = db.batch();
      for (final t in widget.teams) {
        batch.set(t.reference.collection('secret').doc('room'),
            {
              'id': id.text.trim(),
              'code': code.text.trim(),
              'at': FieldValue.serverTimestamp()
            });
      }
      await batch.commit();
      if (mounted) toast(context, 'تصيفط لـ ${widget.teams.length} سكواد');
    });
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        const Center(child: AppIcon('key', size: 72)),
        const SizedBox(height: 16),
        TextField(
            controller: id,
            maxLength: 20,
            textDirection: TextDirection.ltr,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'ID ديال الروم')),
        TextField(
            controller: code,
            maxLength: 20,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(labelText: 'الكود ديال الروم')),
        const SizedBox(height: 8),
        GradientButton(
            label: 'صيفط للسكوادات المسجلة (${widget.teams.length})',
            icon: 'send',
            onPressed: widget.teams.isEmpty ? null : send),
        const Padding(
          padding: EdgeInsets.only(top: 12),
          child: Text('يلا تسجل شي سكواد من بعد، عاود ضغط صيفط.',
              textAlign: TextAlign.center, style: TextStyle(color: muted)),
        ),
      ]);
}

/// اللاعب: كيشوف ID والكود وينسخهم
class RoomInfo extends StatefulWidget {
  final DocRef team;
  const RoomInfo({super.key, required this.team});
  @override
  State<RoomInfo> createState() => _RoomInfoState();
}

class _RoomInfoState extends State<RoomInfo> {
  late final stream = widget.team.collection('secret').doc('room').snapshots();

  Widget box(String icon, String title, String value) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(18),
        decoration: heroBox(),
        child: Column(children: [
          AppIcon(icon, size: 56),
          Text(title, style: const TextStyle(color: muted)),
          Text(value,
              textDirection: TextDirection.ltr,
              style: const TextStyle(
                  fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: 2)),
          const SizedBox(height: 8),
          OutlinedButton.icon(
              icon: const AppIcon('copy', size: 20),
              label: const Text('نسخ'),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: value));
                if (mounted) toast(context, 'تنسخ');
              }),
        ]),
      );

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: stream,
        builder: (context, snap) {
          final id = snap.data?.data()?['id'] as String?;
          final code = snap.data?.data()?['code'] as String?;
          if (id == null || code == null) {
            return const Center(child: Text('مازال ما تصيفطات معلومات الروم'));
          }
          return ListView(padding: const EdgeInsets.all(16), children: [
            box('key', 'ID ديال الروم', id),
            box('code', 'الكود', code),
            const Text('ما تشاركهمش مع شي حد',
                textAlign: TextAlign.center, style: TextStyle(color: muted)),
          ]);
        },
      );
}
