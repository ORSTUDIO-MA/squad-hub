import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'data.dart';
import 'support.dart';
import 'ui.dart';

const faq = [
  ('كيفاش نفتح سكواد؟', 'سير لـ "سكوادي"، كتب السمية والتاغ، وضغط فتح السكواد.'),
  ('كيفاش ننضم لسكواد؟', 'فالإعلانات ضغط "طلب انضمام"، والقائد هو اللي كيقبل.'),
  ('شحال كيبقى الإعلان؟', '7 أيام. ويلا نشرتي واحد جديد كيبدل القديم.'),
  ('كيفاش نرسم الخطط؟', 'من صفحة السكواد ضغط "لوحة الخطط". الرسم كيبان عند كاع الأعضاء.'),
  ('شي واحد كيزعجني', 'ضغط على الإعلان ولا الرسالة، واختار بلاغ ولا حظر.'),
  ('واش معلوماتي باينة؟', 'الإعلانات (بالتصويرة) كيشوفها أي واحد. البروفايل كيشوفوه اللي عندهم حساب. ما تنشرش رقم الهاتف ولا كلمة السر.'),
];

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: brandBar(),
        body: ListView(padding: const EdgeInsets.all(12), children: [
          const Text('مركز المساعدة',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          for (final q in faq)
            Card(
              child: ExpansionTile(
                title: Text(q.$1),
                childrenPadding: const EdgeInsets.all(16),
                children: [Text(q.$2)],
              ),
            ),
          const SizedBox(height: 12),
          GradientButton(
              label: 'دردشة مباشرة مع الدعم',
              icon: 'chat',
              onPressed: () => openSupportChat(context)),
          TextButton(
              onPressed: () => newTicket(context), child: const Text('فتح تذكرة على مشكل')),
          const SizedBox(height: 12),
          StreamBuilder(
            stream: db.collection('tickets').where('from', isEqualTo: uid).snapshots(),
            builder: (context, snap) {
              if (snap.hasError) return const Text('ما قدرناش نجيبو الرسائل ديالك');
              final docs = [
                ...?snap.data?.docs.where((d) => d.data()['lastText'] != '')
              ];
              int at(Object? v) => v is Timestamp ? v.millisecondsSinceEpoch : 1 << 52;
              docs.sort((a, b) => at(b.data()['lastAt']).compareTo(at(a.data()['lastAt'])));
              return Column(children: [for (final d in docs) TicketTile(ticket: d)]);
            },
          ),
          const SizedBox(height: 16),
          const Text('Squad Hub $appVersion',
              textAlign: TextAlign.center, style: TextStyle(color: muted)),
        ]),
      );
}
