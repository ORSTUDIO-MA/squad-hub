import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'admin.dart';
import 'avatar.dart';
import 'data.dart';
import 'help.dart';
import 'pick.dart';
import 'plans.dart';
import 'perks.dart';
import 'social.dart';
import 'ui.dart';

class ProfileScreen extends StatelessWidget {
  final Map<String, dynamic>? me;
  final ValueChanged<int>? go;
  const ProfileScreen({super.key, this.me, this.go});
  @override
  Widget build(BuildContext context) =>
      me == null ? const EditProfile() : ProfileView(me: me!, go: go);
}

class ProfileView extends StatefulWidget {
  final Map<String, dynamic> me;
  final ValueChanged<int>? go;
  const ProfileView({super.key, required this.me, this.go});
  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView> {
  final squadStream =
      db.collection('squads').where('members', arrayContains: uid).limit(1).snapshots();

  Map<String, dynamic> get me => widget.me;
  String v(String k) => '${me[k] ?? '—'}';

  Future<void> copy(String text, String done) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) toast(context, done);
  }

  BoxDecoration box([Color border = line]) => BoxDecoration(
      color: panel,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: border));

  Widget info(String icon, String title, String value) => Container(
        padding: const EdgeInsets.all(12),
        decoration: box(),
        child: Row(children: [
          AppIcon(icon, size: 30),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(color: muted, fontSize: 12)),
              Text(value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800)),
            ]),
          ),
        ]),
      );

  Widget pair(Widget a, Widget b) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          Expanded(child: a),
          const SizedBox(width: 10),
          Expanded(child: b),
        ]),
      );

  Widget header() {
    final name = v('name');
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF3B1791), Color(0xFF0C0A30)]),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: purple),
      ),
      child: Column(children: [
        GestureDetector(
          onTap: () => changePhoto(context),
          child: Stack(alignment: Alignment.bottomRight, children: [
            Avatar(
                id: uid,
                frame: me['frame'] as String?,
                name: name,
                photo: me['photo'] as String?,
                size: 120),
            const CircleAvatar(
                radius: 18, backgroundColor: purple, child: AppIcon('image', size: 22)),
          ]),
        ),
        TextButton(
            onPressed: () => changePhoto(context),
            child: Text(me['photo'] == null ? 'زيد تصويرتك' : 'بدل التصويرة')),
        if (me['photo'] != null)
          TextButton(
              onPressed: () => guard(context,
                  () => db.doc('users/$uid').update({'photo': FieldValue.delete()})),
              child: const Text('حيد التصويرة', style: TextStyle(color: muted))),
        const SizedBox(height: 10),
        PlanName(uid, name,
            center: true,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
        if (Perks.rank(uid) >= 2)
          Wrap(spacing: 10, alignment: WrapAlignment.center, children: [
            for (final f in frames.entries)
              GestureDetector(
                onTap: () =>
                    guard(context, () => db.doc('users/$uid').update({'frame': f.key})),
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(colors: f.value),
                      border: Border.all(
                          color: me['frame'] == f.key ? Colors.white : Colors.transparent,
                          width: 3)),
                ),
              ),
          ]),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
          ActionChip(
              avatar: const Icon(Icons.copy, size: 16),
              label: Text('ID: ${v('gameId')}'),
              onPressed: () => copy(v('gameId'), 'تنسخ الـ ID')),
          Chip(label: Text(v('country'))),
          Chip(avatar: const AppIcon('level', size: 18), label: Text(v('level'))),
        ]),
      ]),
    );
  }

  Widget completion() {
    final done = [
      me['photo'] != null,
      (me['traits'] as List? ?? []).isNotEmpty,
      me['time'] != null,
      me['mode'] != null,
    ].where((x) => x).length;
    final value = (4 + done) / 8;
    if (value >= 1) return const SizedBox();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('البروفايل كامل ${(value * 100).round()}%',
            style: const TextStyle(color: muted, fontSize: 12)),
        const SizedBox(height: 6),
        LinearProgressIndicator(
            value: value, minHeight: 8, borderRadius: BorderRadius.circular(8), color: cyan),
      ]),
    );
  }

  Widget squadCard(Map<String, dynamic> squad) {
    final names = (squad['memberNames'] as Map).values.map((e) => '$e').toList();
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(14),
      decoration: box(purple),
      child: Row(children: [
        const AppIcon('squad', size: 44),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('[${squad['tag']}] ${squad['name']}',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Wrap(spacing: 4, children: [
              for (final n in names.take(5))
                CircleAvatar(
                    radius: 13,
                    backgroundColor: line,
                    child: Text(n.characters.first.toUpperCase(),
                        style: const TextStyle(fontSize: 12))),
              if (names.length > 5) Text('+${names.length - 5}'),
            ]),
          ]),
        ),
        TextButton(onPressed: () => widget.go?.call(2), child: const Text('سكوادي')),
      ]),
    );
  }

  Future<void> deleteAccount() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: const Text('تمسح الحساب نهائياً؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('لا')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('آه')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await guard(context, () async {
      final squads =
          await db.collection('squads').where('members', arrayContains: uid).limit(1).get();
      if (squads.docs.isNotEmpty) {
        if (mounted) toast(context, 'خرج من السكواد (ولا مسحو) أولاً');
        return;
      }
      final user = FirebaseAuth.instance.currentUser!;
      final signedInAt = user.metadata.lastSignInTime;
      // Firebase كيطلب دخول جديد قبل المسح: نتأكدو قبل ما نمسحو المعطيات
      if (signedInAt == null || DateTime.now().difference(signedInAt).inMinutes >= 5) {
        if (mounted) toast(context, errors['requires-recent-login']!);
        return;
      }
      await db.doc('posts/$uid').delete();
      await db.doc('users/$uid').delete();
      await user.delete();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: brandBar(actions: [
          IconButton(
              tooltip: 'خروج',
              icon: const AppIcon('logout'),
              onPressed: () => FirebaseAuth.instance.signOut()),
        ]),
        body: ListView(padding: const EdgeInsets.all(12), children: [
          header(),
          completion(),
          if ((me['traits'] as List? ?? []).isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
                for (final t in me['traits'] as List) Chip(label: Text('$t')),
              ]),
            ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: GradientButton(
                label: 'تعديل البروفايل',
                icon: 'draw',
                onPressed: () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => EditProfile(me: me))),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                icon: const AppIcon('send', size: 18),
                label: const Text('شارك البروفايل'),
                onPressed: () => copy(
                    '${v('name')} · $gameName ID: ${v('gameId')} · ${v('role')} · ${v('level')}\n'
                        'https://orstudio-ma.github.io/squad-hub/',
                    'تنسخ البروفايل، لصقو فين ما بغيتي'),
              ),
            ),
          ]),
          const SizedBox(height: 10),
          pair(info('controller', 'اللعبة', gameName), info('crosshair', 'الرول', v('role'))),
          pair(info('chat', 'اللغة', v('lang')), info('history', 'وقت اللعب', v('time'))),
          pair(info('tactics', 'المود المفضل', v('mode')),
              info('support', 'الميكرو', me['mic'] == false ? 'بلا ميكرو' : 'عندي ميكرو')),
          StreamBuilder(
            stream: squadStream,
            builder: (context, snap) {
              final docs = snap.data?.docs ?? [];
              return docs.isEmpty ? const SizedBox() : squadCard(docs.first.data());
            },
          ),
          const SizedBox(height: 16),
          ValueListenableBuilder(
            valueListenable: Perks.all,
            builder: (context, _, __) {
              final plan = Perks.of(uid);
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: cardBox(planColors[plan] ?? line),
                child: ListTile(
                  leading: Icon(planIcons[plan] ?? Icons.sports_esports,
                      color: planColors[plan] ?? muted, size: 32),
                  title: Text('خطتك: ${planTitles[plan]}'),
                  subtitle:
                      Text('رسائل اليوم: ${Perks.usedToday} / ${messageLimits[plan]}'),
                ),
              );
            },
          ),
          OutlinedButton.icon(
              icon: const AppIcon('players', size: 20),
              label: const Text('الأصدقاء ديالي'),
              onPressed: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => const FriendsScreen()))),
          const SizedBox(height: 8),
          GradientButton(
              label: 'الاشتراكات',
              icon: 'crown',
              onPressed: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => const PlansScreen()))),
          const SizedBox(height: 8),
          const AccountTools(),
          OutlinedButton.icon(
              icon: const AppIcon('support', size: 20),
              label: const Text('المساعدة والدعم'),
              onPressed: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => const HelpScreen()))),
          TextButton(onPressed: deleteAccount, child: const Text('مسح الحساب')),
        ]),
      );
}

class EditProfile extends StatefulWidget {
  final Map<String, dynamic>? me;
  const EditProfile({super.key, this.me});
  @override
  State<EditProfile> createState() => _EditProfileState();
}

class _EditProfileState extends State<EditProfile> {
  late final name = TextEditingController(text: widget.me?['name'] as String? ?? '');
  late final gameId = TextEditingController(text: widget.me?['gameId'] as String? ?? '');
  late String role = pick('role', roles, roles.first);
  late String level = pick('level', levels, levels.first);
  late String country = pick('country', countries, countries.first);
  late String lang = pick('lang', languages, languages.first);
  late String time = pick('time', playTimes, playTimes.last);
  late String mode = pick('mode', modes, modes.first);
  late bool mic = widget.me?['mic'] != false;
  late final traits = {...List<String>.from(widget.me?['traits'] as List? ?? [])};

  String pick(String key, List<String> items, String fallback) {
    final value = widget.me?[key];
    return items.contains(value) ? value as String : fallback;
  }

  @override
  void dispose() {
    name.dispose();
    gameId.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (name.text.trim().isEmpty || gameId.text.trim().isEmpty) {
      toast(context, 'كتب السمية والـ ID');
      return;
    }
    final navigator = Navigator.of(context);
    final editing = widget.me != null;
    await guard(context, () async {
      await db.doc('users/$uid').set({
        'name': name.text.trim(),
        'gameId': gameId.text.trim(),
        'role': role,
        'level': level,
        'country': country,
        'lang': lang,
        'time': time,
        'mode': mode,
        'mic': mic,
        'traits': traits.toList(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      if (editing) navigator.pop();
    });
  }

  Widget choose(String title, String icon, List<String> items, String value,
          ValueChanged<String> set) =>
      Choices(
          title: title,
          icon: icon,
          items: items,
          value: value,
          onChanged: (v) => setState(() => set(v)));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: brandBar(actions: [
          if (widget.me == null)
            IconButton(
                icon: const AppIcon('logout'), onPressed: () => FirebaseAuth.instance.signOut()),
        ]),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          TextField(
              controller: name,
              maxLength: 30,
              decoration: const InputDecoration(labelText: 'السمية فاللعبة')),
          TextField(
              controller: gameId,
              maxLength: 20,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'ID ديال اللعبة')),
          const SizedBox(height: 8),
          choose('الرول', 'crosshair', roles, role, (v) => role = v),
          choose('المستوى', 'level', levels, level, (v) => level = v),
          choose('البلد', 'map_pin', countries, country, (v) => country = v),
          choose('اللغة', 'chat', languages, lang, (v) => lang = v),
          choose('وقت اللعب', 'history', playTimes, time, (v) => time = v),
          choose('المود', 'tactics', modes, mode, (v) => mode = v),
          const Text('الصفات ديالك (حتى لـ 4)', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final t in traitList)
              FilterChip(
                label: Text(t),
                selected: traits.contains(t),
                onSelected: (on) => setState(() {
                  if (!on) {
                    traits.remove(t);
                  } else if (traits.length < 4) {
                    traits.add(t);
                  }
                }),
              ),
          ]),
          SwitchListTile(
              value: mic,
              title: const Text('عندي ميكرو'),
              onChanged: (v) => setState(() => mic = v)),
          GradientButton(label: 'حفظ', icon: 'save', onPressed: save),
        ]),
      );
}
