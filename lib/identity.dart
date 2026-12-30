import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'avatar.dart';
import 'data.dart';
import 'perks.dart';
import 'plans.dart';
import 'social.dart';
import 'ui.dart';

/// خلفيات البروفايل والسكواد (المشتركين Premium و Plus)
const banners = {
  'brand': [Color(0xFF7B2FF7), Color(0xFF19C3F5)],
  'royal': [Color(0xFF7A4B00), Color(0xFFFFC83D)],
  'galaxy': [Color(0xFF2B0A5E), Color(0xFFD64BFF)],
  'crimson': [Color(0xFF4A0614), Color(0xFFFF3D6E)],
  'emerald': [Color(0xFF03362A), Color(0xFF1FE0A0)],
  'night': [Color(0xFF02010D), Color(0xFF2E2A78)],
  'aurora': [Color(0xFF03214A), Color(0xFF00C9A7), Color(0xFFB45CFF)],
  'lava': [Color(0xFF1A0000), Color(0xFFD50000), Color(0xFFFF9100)],
};

/// الرمز اللي كيبان فالغلاف
const emblems = {
  'logo': Icons.shield,
  'fire': Icons.local_fire_department,
  'bolt': Icons.bolt,
  'target': Icons.gps_fixed,
  'trophy': Icons.emoji_events,
  'star': Icons.auto_awesome,
};

LinearGradient bannerGradient(String? owner, Object? key) => LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: (Perks.rank(owner) >= 2 && allowed(owner, key) ? banners[key] : null) ??
        banners['brand']!);

/// الغلاف مع اللوغو والتصويرة فوقو
class Cover extends StatelessWidget {
  final Gradient gradient;
  final Widget avatar;
  final String? emblem;
  const Cover({super.key, required this.gradient, required this.avatar, this.emblem});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 180,
        child: Stack(alignment: Alignment.topCenter, children: [
          Container(
            height: 118,
            decoration: BoxDecoration(gradient: gradient),
            alignment: AlignmentDirectional.centerEnd,
            child: Opacity(
              opacity: .22,
              child: emblem == null || emblem == 'logo' || emblems[emblem] == null
                  ? const Image(image: AssetImage('assets/logo.png'), width: 118, height: 118)
                  : Icon(emblems[emblem], size: 112, color: Colors.white),
            ),
          ),
          Positioned(
            top: 56,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(color: panel, shape: BoxShape.circle),
              child: avatar,
            ),
          ),
        ]),
      );
}

/// بطاقة اللاعب: كتستعمل فالبروفايل ديالي وديال الآخرين
class PlayerHero extends StatelessWidget {
  final String id;
  final Map<String, dynamic> data;
  final VoidCallback? onPhoto;
  final Widget? extra;
  const PlayerHero({super.key, required this.id, required this.data, this.onPhoto, this.extra});

  Widget stat(String icon, String title, Object? value) => Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
              color: navy,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: line)),
          child: Column(children: [
            AppIcon(icon, size: 28),
            const SizedBox(height: 4),
            Text('${value ?? '—'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
            Text(title, style: const TextStyle(color: muted, fontSize: 10)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: Perks.all,
        builder: (context, _, __) {
          final name = '${data['name']}';
          final plan = Perks.of(id);
          final color = planColors[plan] ?? purple;
          final motto = data['motto'] as String? ?? '';
          final traits = List<String>.from(data['traits'] as List? ?? []);
          final picture = Avatar(
              id: id,
              frame: data['frame'] as String?,
              name: name,
              photo: data['photo'] as String?,
              size: 112);
          return Container(
            clipBehavior: Clip.antiAlias,
            decoration: cardBox(color).copyWith(
                boxShadow: [BoxShadow(color: color.withOpacity(.3), blurRadius: 18)]),
            child: Column(children: [
              Cover(
                gradient: bannerGradient(id, data['banner']),
                emblem: Perks.rank(id) >= 2 ? data['emblem'] as String? : null,
                avatar: GestureDetector(
                  onTap: onPhoto,
                  child: Stack(alignment: Alignment.bottomRight, children: [
                    picture,
                    if (onPhoto != null)
                      const CircleAvatar(
                          radius: 17,
                          backgroundColor: Colors.white,
                          child: Icon(Icons.photo_camera, size: 20, color: purple)),
                  ]),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                child: Column(children: [
                  PlanName(id, name,
                      center: true,
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                  if (Perks.rank(id) >= 2 && motto.isNotEmpty)
                    Text('«$motto»',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: color, fontStyle: FontStyle.italic)),
                  const SizedBox(height: 6),
                  if (plan != 'free')
                    Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      decoration: BoxDecoration(
                          color: color.withOpacity(.15),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: color)),
                      child: Text('مشترك ${planTitles[plan]}',
                          style: TextStyle(
                              color: color, fontSize: 12, fontWeight: FontWeight.w900)),
                    ),
                  if (id != uid) OnlineDot(isOnline(data['lastSeen'])),
                  if (extra != null) extra!,
                  const SizedBox(height: 10),
                  Row(children: [
                    stat('crosshair', 'الرول', data['role']),
                    stat('level', 'المستوى', data['level']),
                    stat('map_pin', 'البلد', data['country']),
                  ]),
                  if (traits.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 6,
                          runSpacing: 6,
                          children: [for (final t in traits) Chip(label: Text(t))]),
                    ),
                ]),
              ),
            ]),
          );
        },
      );
}

/// دوائر الألوان
class Swatches extends StatelessWidget {
  final Map<String, List<Color>> colors;
  final Object? selected;
  final ValueChanged<String>? onPick;
  final Set<String> locked;
  const Swatches(
      {super.key, required this.colors, this.selected, this.onPick, this.locked = const {}});
  @override
  Widget build(BuildContext context) => Wrap(spacing: 12, runSpacing: 12, children: [
        for (final c in colors.entries)
          GestureDetector(
            onTap: onPick == null || locked.contains(c.key) ? null : () => onPick!(c.key),
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(colors: c.value),
                  border: Border.all(
                      color: selected == c.key ? Colors.white : Colors.transparent, width: 3)),
              child: onPick == null || locked.contains(c.key)
                  ? Icon(plusOnly.contains(c.key) ? Icons.diamond : Icons.lock, size: 18)
                  : selected == c.key
                      ? const Icon(Icons.check)
                      : null,
            ),
          ),
      ]);
}

/// خانة المشتركين: الإطار، الغلاف والجملة
class CustomizeScreen extends StatefulWidget {
  const CustomizeScreen({super.key});
  @override
  State<CustomizeScreen> createState() => _CustomizeScreenState();
}

class _CustomizeScreenState extends State<CustomizeScreen> {
  final stream = db.doc('users/$uid').snapshots();

  void set(String key, String value) =>
      guard(context, () => db.doc('users/$uid').update({key: value}));

  Future<void> editMotto(String old) async {
    final input = TextEditingController(text: old);
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('الجملة ديالك'),
        content: TextField(controller: input, maxLength: 40),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, input.text.trim()),
              child: const Text('حفظ')),
        ],
      ),
    );
    if (value != null && mounted) set('motto', value);
  }

  Widget section(String title, Widget child) => Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(16),
        decoration: cardBox(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          child,
        ]),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: brandBar(),
        body: StreamBuilder(
          stream: stream,
          builder: (context, snap) {
            final me = snap.data?.data();
            if (me == null) return const Center(child: CircularProgressIndicator());
            return ValueListenableBuilder(
              valueListenable: Perks.all,
              builder: (context, _, __) {
                final open = Perks.rank(uid) >= 2;
                final locked = Perks.rank(uid) >= 3 ? <String>{} : plusOnly;
                final motto = me['motto'] as String? ?? '';
                return ListView(padding: const EdgeInsets.all(12), children: [
                  const Text('خانة المشتركين',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: gold)),
                  const SizedBox(height: 12),
                  PlayerHero(id: uid, data: me),
                  if (!open)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: GradientButton(
                          label: 'خاصة بـ Premium و Plus · شوف الخطط',
                          icon: 'lock',
                          onPressed: () => Navigator.push(context,
                              MaterialPageRoute(builder: (_) => const PlansScreen()))),
                    ),
                  if (open)
                    TextButton(
                        onPressed: () => guard(
                            context,
                            () => db.doc('users/$uid').update({
                                  'frame': FieldValue.delete(),
                                  'banner': FieldValue.delete(),
                                  'emblem': FieldValue.delete(),
                                  'motto': FieldValue.delete(),
                                })),
                        child: const Text('رجع للشكل الأصلي')),
                  section(
                      'لون الإطار',
                      Swatches(
                          colors: frames,
                          locked: locked,
                          selected: me['frame'],
                          onPick: open ? (k) => set('frame', k) : null)),
                  section(
                      'لون الغلاف',
                      Swatches(
                          colors: banners,
                          locked: locked,
                          selected: me['banner'] ?? 'brand',
                          onPick: open ? (k) => set('banner', k) : null)),
                  section(
                      'رمز الغلاف',
                      Wrap(spacing: 10, runSpacing: 10, children: [
                        for (final e in emblems.entries)
                          GestureDetector(
                            onTap: open ? () => set('emblem', e.key) : null,
                            child: Container(
                              width: 52,
                              height: 52,
                              decoration: cardBox(
                                  (me['emblem'] ?? 'logo') == e.key ? gold : line),
                              child: Icon(e.value,
                                  color: (me['emblem'] ?? 'logo') == e.key ? gold : muted),
                            ),
                          ),
                      ])),
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text('💎 = ألوان خاصة بـ Plus',
                        textAlign: TextAlign.center, style: TextStyle(color: muted)),
                  ),
                  section(
                      'جملة تحت السمية',
                      OutlinedButton.icon(
                          icon: const AppIcon('draw', size: 20),
                          label: Text(motto.isEmpty ? 'كتب جملة' : motto),
                          onPressed: open ? () => editMotto(motto) : null)),
                ]);
              },
            );
          },
        ),
      );
}
