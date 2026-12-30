import 'package:flutter/material.dart';

import 'data.dart';
import 'perks.dart';
import 'ui.dart';

const gold = Color(0xFFFFC83D);
const blue = Color(0xFF2E9BFF);
const violet = Color(0xFFB45CFF);

class Plan {
  final String name;
  final int price;
  final Color color;
  final IconData badge;
  final List<String> features;
  const Plan(this.name, this.price, this.color, this.badge, this.features);
}

const plans = [
  Plan('FREE', 0, Color(0xFF8A8DB5), Icons.sports_esports, [
    '100 رسالة يومياً',
    'إعلانات المنصة ظاهرة',
    'استعمال الوظائف الأساسية',
    'إنشاء السكواد والانضمام إليه',
    'خطط اللعب الأساسية',
  ]),
  Plan('BLUE', 19, blue, Icons.verified, [
    'إزالة الإعلانات',
    'شارة زرقاء',
  ]),
  Plan('PREMIUM', 39, gold, Icons.workspace_premium, [
    '500 رسالة يومياً',
    'إزالة الإعلانات',
    'شارة Premium ذهبية',
    'تخصيص الملف الشخصي',
    'ألوان وإطارات خاصة',
    'أولوية الدعم',
    'مزايا إضافية للخطط التكتيكية',
  ]),
  Plan('PLUS', 59, violet, Icons.diamond, [
    'جميع مزايا Premium',
    'حد رسائل مرتفع جداً',
    'إزالة الإعلانات',
    'تخصيصات متقدمة وحصرية',
    'شارة Plus خاصة',
    'مزايا متقدمة للسكواد',
    'أولوية دعم أعلى',
    'حدود أكبر للإعلانات والخطط التكتيكية',
  ]),
];

class PlanCard extends StatelessWidget {
  final Plan plan;
  const PlanCard({super.key, required this.plan});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        clipBehavior: Clip.antiAlias,
        decoration: cardBox(plan.color),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
                gradient: LinearGradient(colors: [plan.color.withOpacity(.4), panel])),
            child: Row(children: [
              Icon(plan.badge, size: 40, color: plan.color),
              const SizedBox(width: 12),
              Expanded(
                child: Text(plan.name,
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                        fontSize: 22, fontWeight: FontWeight.w900, color: plan.color)),
              ),
              Column(children: [
                Text('${plan.price} DH',
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                if (plan.price > 0)
                  const Text('فالشهر', style: TextStyle(color: muted, fontSize: 12)),
              ]),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final feature in plan.features)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.check_circle, size: 20, color: plan.color),
                    const SizedBox(width: 10),
                    Expanded(child: Text(feature)),
                  ]),
                ),
              const SizedBox(height: 6),
              // الأداء مازال ما تربطش
              OutlinedButton(
                  onPressed: null,
                  child: Text(plan.name.toLowerCase() == Perks.of(uid)
                      ? 'الخطة ديالك'
                      : plan.price == 0
                          ? 'مجانية'
                          : 'غير متوفر حالياً')),
            ]),
          ),
        ]),
      );
}

class PlansScreen extends StatelessWidget {
  const PlansScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: brandBar(),
        body: ListView(padding: const EdgeInsets.all(12), children: [
          const Text('الاشتراكات',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
          const Padding(
            padding: EdgeInsets.only(top: 4, bottom: 16),
            child: Text('الأداء غادي يتفتح من بعد ما نربطوه بنظام دفع آمن',
                textAlign: TextAlign.center, style: TextStyle(color: muted)),
          ),
          for (final plan in plans) PlanCard(plan: plan),
        ]),
      );
}
