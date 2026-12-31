import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'admin.dart';
import 'avatar.dart';
import 'data.dart';
import 'help.dart';
import 'pick.dart';
import 'plans.dart';
import 'perks.dart';
import 'social.dart';
import 'identity.dart';
import 'idcard.dart';
import 'player.dart';
import 'ranking.dart';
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

  void push(Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  void edit() => push(EditProfile(me: me));

  Future<void> editBio() async {
    final input = TextEditingController(text: me['bio'] as String? ?? '');
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('نبذة عليك'),
        content: TextField(controller: input, maxLength: 150, maxLines: 3),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, input.text.trim()),
              child: const Text('حفظ')),
        ],
      ),
    );
    if (value == null || !mounted) return;
    await guard(context, () => db.doc('users/$uid').update({'bio': value}));
  }

  Widget stat(String icon, String value, String label, [VoidCallback? onTap]) => Expanded(
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: cardBox(),
            child: Column(children: [
              AppIcon(icon, size: 28),
              Text(value,
                  style:
                      const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: cyan)),
              Text(label, style: const TextStyle(color: muted, fontSize: 11)),
            ]),
          ),
        ),
      );

  Widget completion() {
    final missing = [
      if (me['photo'] == null) ('image', 'زيد تصويرتك', () => changePhoto(context)),
      if ((me['bio'] as String? ?? '').isEmpty) ('draw', 'كتب نبذة عليك', editBio),
      if ((me['traits'] as List? ?? []).isEmpty) ('level', 'اختار الصفات ديالك', edit),
    ];
    if (missing.isEmpty) return const SizedBox();
    final value = (3 - missing.length) / 3;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: cardBox(cyan),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('كمل البروفايل ديالك', style: TextStyle(fontWeight: FontWeight.w900)),
        const SizedBox(height: 8),
        LinearProgressIndicator(
            value: .4 + value * .6,
            minHeight: 8,
            borderRadius: BorderRadius.circular(8),
            color: cyan),
        for (final m in missing)
          ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: AppIcon(m.$1, size: 24),
              title: Text(m.$2),
              trailing: const Icon(Icons.add_circle, color: cyan),
              onTap: m.$3),
      ]),
    );
  }

  Widget detail(String icon, String title, String value) => Container(
        padding: const EdgeInsets.all(8),
        decoration: cardBox(),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          AppIcon(icon, size: 28),
          const SizedBox(height: 4),
          Text(title, style: const TextStyle(color: muted, fontSize: 11)),
          Text(value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
        ]),
      );

  Widget mine(Map<String, dynamic>? squad, String? squadId) {
    final friends = (me['friends'] as List? ?? []).length;
    final bio = me['bio'] as String? ?? '';
    return ListView(padding: const EdgeInsets.all(12), children: [
      PlayerHero(
        id: uid,
        data: me,
        onPhoto: () => changePhoto(context),
        extra: ActionChip(
            avatar: const AppIcon('copy', size: 18),
            label: Text('ID: ${v('gameId')}'),
            onPressed: () => copyText(context, v('gameId'), 'تنسخ الـ ID')),
      ),
      if (me['photo'] != null)
        TextButton(
            onPressed: () => guard(context, () async {
                  await db.doc('users/$uid').update({'photo': FieldValue.delete()});
                  await syncPostPhoto(null);
                }),
            child: const Text('حيد التصويرة', style: TextStyle(color: muted))),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: GradientButton(label: 'تعديل', icon: 'draw', onPressed: edit)),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton.icon(
              icon: const AppIcon('profile', size: 20),
              label: const Text('بطاقة اللاعب'),
              onPressed: () => push(IdCardScreen(
                  me: me, squad: squad == null ? null : '${squad['name']}'))),
        ),
      ]),
      const SizedBox(height: 12),
      Row(children: [
        stat('players', '$friends', 'الأصدقاء', () => push(const FriendsScreen())),
        stat('squad', squad == null ? '—' : '${(squad['members'] as List).length}', 'السكواد',
            () => widget.go?.call(2)),
        stat('chat', '${Perks.usedToday}', 'رسائل اليوم'),
      ]),
      completion(),
      // كتبان غير للمشتركين Premium و Plus
      ValueListenableBuilder(
        valueListenable: Perks.all,
        builder: (context, _, __) => Perks.rank(uid) < 2
            ? const SizedBox()
            : Container(
                margin: const EdgeInsets.only(top: 12),
                decoration: cardBox(gold),
                child: ListTile(
                  leading: const IconTile('crown', size: 44),
                  title: const Text('خانة المشتركين',
                      style: TextStyle(color: gold, fontWeight: FontWeight.w900)),
                  subtitle: const Text('الإطار، الغلاف والألوان',
                      style: TextStyle(color: muted, fontSize: 12)),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                  onTap: () => push(const CustomizeScreen()),
                ),
              ),
      ),
      Container(
        margin: const EdgeInsets.only(top: 12),
        decoration: cardBox(),
        child: ListTile(
          title: const Text('نبذة عليا', style: TextStyle(color: muted, fontSize: 12)),
          subtitle: Text(bio.isEmpty ? 'ضغط باش تكتب شي حاجة على راسك' : bio,
              style: const TextStyle(color: Colors.white, height: 1.6)),
          trailing: const AppIcon('draw', size: 22),
          onTap: editBio,
        ),
      ),
      const SizedBox(height: 12),
      GridView.count(
        crossAxisCount: 3,
        childAspectRatio: 1.05,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          detail('controller', 'اللعبة', gameName),
          detail('chat', 'اللغة', v('lang')),
          detail('history', 'وقت اللعب', v('time')),
          detail('tactics', 'المود', v('mode')),
          detail('support', 'الميكرو', me['mic'] == false ? 'بلا' : 'عندي'),
          detail('map_pin', 'البلد', v('country')),
        ],
      ),
      if (squadId != null) SquadTrophies(key: ValueKey(squadId), squadId: squadId),
    ]);
  }

  Widget row(String icon, String title, VoidCallback onTap) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: cardBox(),
        child: ListTile(
          leading: AppIcon(icon, size: 30),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: muted),
          onTap: onTap,
        ),
      );

  Widget account() => ListView(padding: const EdgeInsets.all(12), children: [
        ValueListenableBuilder(
          valueListenable: Perks.all,
          builder: (context, _, __) {
            final plan = Perks.of(uid);
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(8),
              decoration: cardBox(planColors[plan] ?? line),
              child: ListTile(
                leading: Icon(planIcons[plan] ?? Icons.sports_esports,
                    color: planColors[plan] ?? muted, size: 36),
                title: Text('خطتك: ${planTitles[plan]}',
                    style: const TextStyle(fontWeight: FontWeight.w900)),
                subtitle: Text('رسائل اليوم: ${Perks.usedToday} / ${messageLimits[plan]}'),
              ),
            );
          },
        ),
        const AccountTools(),
        row('crown', 'الاشتراكات', () => push(const PlansScreen())),
        row('players', 'الأصدقاء ديالي', () => push(const FriendsScreen())),
        row('support', 'المساعدة والدعم', () => push(const HelpScreen())),
        row('logout', 'خروج', () => FirebaseAuth.instance.signOut()),
        const SizedBox(height: 16),
        TextButton(
            onPressed: deleteAccount,
            child: const Text('مسح الحساب', style: TextStyle(color: Colors.redAccent))),
      ]);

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
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('حسابي', style: TextStyle(fontWeight: FontWeight.w900)),
            bottom: const TabBar(tabs: [
              Tab(icon: AppIcon('profile'), text: 'بروفايلي'),
              Tab(icon: AppIcon('lock'), text: 'الحساب'),
            ]),
          ),
          body: TabBarView(children: [
            StreamBuilder(
              stream: squadStream,
              builder: (context, snap) {
                final docs = snap.data?.docs ?? [];
                return docs.isEmpty
                    ? mine(null, null)
                    : mine(docs.first.data(), docs.first.id);
              },
            ),
            account(),
          ]),
        ),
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
