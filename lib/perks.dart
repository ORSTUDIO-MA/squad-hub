import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'data.dart';
import 'plans.dart';
import 'ui.dart';

/// الخطط: شكون عندو شنو، والحدود ديال كل خطة
const planRank = {'free': 0, 'blue': 1, 'premium': 2, 'plus': 3};
const messageLimits = {'free': 100, 'blue': 100, 'premium': 500, 'plus': 5000};
const boardLimits = {'free': 3, 'blue': 3, 'premium': 10, 'plus': 30};
const planColors = {'blue': blue, 'premium': gold, 'plus': violet};
const planIcons = {
  'blue': Icons.verified,
  'premium': Icons.workspace_premium,
  'plus': Icons.diamond,
};
const planTitles = {'free': 'FREE', 'blue': 'BLUE', 'premium': 'PREMIUM', 'plus': 'PLUS'};

/// هادو خاصين غير بـ Plus
const plusOnly = {'rainbow', 'inferno', 'aurora', 'lava'};

bool allowed(String? id, Object? key) => !plusOnly.contains(key) || Perks.rank(id) >= 3;

/// ألوان الإطار (Premium و Plus)
const frames = {
  'gold': [Color(0xFFFFE08A), Color(0xFFE09A00)],
  'violet': [Color(0xFFE2A8FF), Color(0xFF7B2FF7)],
  'red': [Color(0xFFFF8A8A), Color(0xFFD1145A)],
  'green': [Color(0xFF8AFFC1), Color(0xFF00A86B)],
  'ice': [Color(0xFFFFFFFF), Color(0xFF19C3F5)],
  'pink': [Color(0xFFFFB3E6), Color(0xFFFF3DA6)],
  'rainbow': [Color(0xFFFF3D6E), Color(0xFFFFC83D), Color(0xFF1FE0A0), Color(0xFF19C3F5)],
  'inferno': [Color(0xFFFFF176), Color(0xFFFF7A00), Color(0xFFD50000)],
};

class Perks {
  static final all = ValueNotifier<Map<String, String>>({});
  static String? usageDay;
  static int usageCount = 0;
  static StreamSubscription? _plans;
  static StreamSubscription? _usage;

  static int get today {
    final d = DateTime.now().toUtc();
    return d.year * 10000 + d.month * 100 + d.day;
  }

  static int get usedToday => usageDay == '$today' ? usageCount : 0;

  static String of(String? id) => all.value[id] ?? 'free';

  static int rank(String? id) => planRank[of(id)] ?? 0;

  static void start() {
    FirebaseAuth.instance.authStateChanges().listen((user) {
      _plans?.cancel();
      _usage?.cancel();
      usageDay = null;
      usageCount = 0;
      _plans = db.collection('plans').snapshots().listen((s) {
        final now = Timestamp.now();
        all.value = {
          for (final d in s.docs)
            if (d.data()['until'] == null || (d.data()['until'] as Timestamp).compareTo(now) > 0)
              d.id: '${d.data()['plan']}'
        };
      }, onError: (_) {});
      if (user == null) return;
      _usage = db.doc('usage/${user.uid}').snapshots().listen((d) {
        usageDay = '${d.data()?['day']}';
        usageCount = (d.data()?['count'] as num?)?.toInt() ?? 0;
      }, onError: (_) {});
    });
  }
}

/// كيصيفط رسالة وكيحسبها فالحد اليومي
Future<void> sendMessage(BuildContext context, DocumentReference<Map<String, dynamic>> room,
    Map<String, dynamic> data) async {
  final limit = messageLimits[Perks.of(uid)]!;
  final used = Perks.usedToday;
  if (used >= limit) {
    toast(context, 'وصلتي لـ $limit رسالة اليوم. رجع غدا ولا بدل الخطة');
    throw const LimitReached();
  }
  final message = room.collection('messages').doc();
  final usage = db.doc('usage/$uid');

  Future<void> write(bool sameDay) {
    final batch = db.batch();
    // merge ضرورية: بلاها increment كيرجع العداد لـ 1 والقواعد كترفض الرسالة
    batch.set(
        usage,
        {
          'day': Perks.today,
          'count': sameDay ? FieldValue.increment(1) : 1,
          'msg': message.id,
          'at': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true));
    batch.set(message, data);
    return batch.commit();
  }

  try {
    await write(Perks.usageDay == '${Perks.today}');
  } on FirebaseException catch (e) {
    if (e.code != 'permission-denied') rethrow;
    // العداد اللي فالهاتف يقدر يكون قديم: نقراوه من السيرفر ونعاودو
    try {
      final now = await usage.get(const GetOptions(source: Source.server));
      await write('${now.data()?['day']}' == '${Perks.today}');
    } on FirebaseException catch (e) {
      if (e.code != 'permission-denied') rethrow;
      // القواعد القديمة مازال ما تبدلوش
      await message.set(data);
    }
  }
}

class LimitReached implements Exception {
  const LimitReached();
}

/// الشارة حدا السمية
class PlanBadge extends StatelessWidget {
  final String? id;
  final double size;
  const PlanBadge(this.id, {super.key, this.size = 18});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: Perks.all,
        builder: (context, plans, _) {
          final plan = plans[id];
          final icon = planIcons[plan];
          if (icon == null) return const SizedBox();
          return Padding(
            padding: const EdgeInsetsDirectional.only(start: 4),
            child: Icon(icon, size: size, color: planColors[plan]),
          );
        },
      );
}

class PlanName extends StatelessWidget {
  final String? id;
  final String name;
  final TextStyle? style;
  final bool center;
  const PlanName(this.id, this.name, {super.key, this.style, this.center = false});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: center ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: center ? MainAxisAlignment.center : MainAxisAlignment.start,
        children: [
          Flexible(
              child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: style)),
          PlanBadge(id, size: (style?.fontSize ?? 15) + 3),
        ],
      );
}

/// إعلان المنصة: كيبان غير للخطة المجانية
class SponsorCard extends StatefulWidget {
  const SponsorCard({super.key});
  @override
  State<SponsorCard> createState() => _SponsorCardState();
}

class _SponsorCardState extends State<SponsorCard> {
  final stream = db.doc('config/ad').snapshots();

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: Perks.all,
        builder: (context, _, __) => StreamBuilder(
          stream: stream,
          builder: (context, snap) {
            final text = snap.data?.data()?['text'] as String? ?? '';
            if (text.isEmpty || Perks.of(uid) != 'free') return const SizedBox();
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: cardBox(gold),
              child: ListTile(
                leading: const AppIcon('lightning', size: 30),
                title: const Text('إعلان', style: TextStyle(color: muted, fontSize: 11)),
                subtitle: Text(text, style: const TextStyle(color: Colors.white)),
              ),
            );
          },
        ),
      );
}

/// الأدمين كيعطي خطة فابور
Future<void> grantPlan(BuildContext context, String id, String name) async {
  var plan = Perks.of(id) == 'free' ? 'premium' : Perks.of(id);
  var days = 30;
  final ok = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: navy,
    isScrollControlled: true,
    builder: (context) => StatefulBuilder(
      builder: (context, update) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('خطة $name',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
            const SizedBox(height: 12),
            Wrap(spacing: 8, children: [
              for (final p in ['free', 'blue', 'premium', 'plus'])
                ChoiceChip(
                    label: Text(p == 'free' ? 'حيد الخطة' : planTitles[p]!),
                    selected: plan == p,
                    onSelected: (_) => update(() => plan = p)),
            ]),
            const SizedBox(height: 8),
            if (plan != 'free')
              Wrap(spacing: 8, children: [
                for (final d in const {7: 'سيمانة', 30: 'شهر', 90: '3 شهور', 365: 'عام', 0: 'ديما'}
                    .entries)
                  ChoiceChip(
                      label: Text(d.value),
                      selected: days == d.key,
                      onSelected: (_) => update(() => days = d.key)),
              ]),
            const SizedBox(height: 12),
            GradientButton(
                label: 'تأكيد', icon: 'check', onPressed: () => Navigator.pop(context, true)),
          ]),
        ),
      ),
    ),
  );
  if (ok != true || !context.mounted) return;
  await guard(context, () async {
    final ref = db.doc('plans/$id');
    if (plan == 'free') {
      await ref.delete();
    } else {
      await ref.set({
        'plan': plan,
        'until':
            days == 0 ? null : Timestamp.fromDate(DateTime.now().add(Duration(days: days))),
        'at': FieldValue.serverTimestamp(),
      });
    }
    if (context.mounted) toast(context, 'تبدلات الخطة');
  });
}
