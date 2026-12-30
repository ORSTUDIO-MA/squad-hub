import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'data.dart';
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

  Future<void> contact(BuildContext context) async {
    final input = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('راسل الدعم'),
        content: TextField(controller: input, maxLength: 300, maxLines: 4),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, input.text.trim()),
              child: const Text('صيفط')),
        ],
      ),
    );
    if (text == null || text.isEmpty || !context.mounted) return;
    await guard(context, () async {
      await db.collection('reports').add(
          {'from': uid, 'target': 'support', 'reason': text, 'at': FieldValue.serverTimestamp()});
      if (context.mounted) toast(context, 'وصلتنا الرسالة');
    });
  }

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
          GradientButton(label: 'راسل الدعم', icon: 'support', onPressed: () => contact(context)),
          const SizedBox(height: 16),
          const Text('Squad Hub $appVersion',
              textAlign: TextAlign.center, style: TextStyle(color: muted)),
        ]),
      );
}
