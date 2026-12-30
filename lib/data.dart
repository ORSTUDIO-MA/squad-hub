import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

const appName = 'Squad Hub';
const gameName = 'Free Fire';
const roles = ['Rusher', 'Sniper', 'Support', 'Leader'];
const levels = ['مبتدئ', 'متوسط', 'محترف'];

FirebaseFirestore get db => FirebaseFirestore.instance;
String get uid => FirebaseAuth.instance.currentUser!.uid;

const errors = {
  'invalid-credential': 'الإيميل ولا كلمة السر غالطين',
  'invalid-email': 'الإيميل ماشي صحيح',
  'email-already-in-use': 'هاد الإيميل عندو حساب، ضغط دخول',
  'weak-password': 'كلمة السر خاصها 6 حروف على الأقل',
  'missing-password': 'دخل كلمة السر',
  'unauthorized-domain': 'الدخول بجوجل مازال ما تفعلش، دخل بالإيميل',
  'permission-denied': 'ما عندكش الصلاحية',
  'network-request-failed': 'كاين مشكل فالإنترنت',
  'requires-recent-login': 'خرج وعاود دخل، ومن بعد جرب',
};

/// كينفذ العملية وكيبين الخطأ يلا وقع
Future<void> guard(BuildContext context, Future<Object?> Function() action) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
  } on FirebaseException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(errors[e.code] ?? e.message ?? e.code)));
  }
}

void toast(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

Future<void> report(BuildContext context, String target,
    {String? about, String? text}) async {
  final reason = await showDialog<String>(
    context: context,
    builder: (context) => SimpleDialog(title: const Text('سبب البلاغ'), children: [
      for (final r in ['نصب', 'سب', 'حساب مزور', 'إزعاج'])
        SimpleDialogOption(onPressed: () => Navigator.pop(context, r), child: Text(r)),
    ]),
  );
  if (reason == null || !context.mounted) return;
  await guard(context, () async {
    await db.collection('reports').add({
      'from': uid,
      'target': target,
      'reason': reason,
      if (about != null) 'about': about,
      if (text != null) 'text': text,
      'at': FieldValue.serverTimestamp(),
    });
    if (context.mounted) toast(context, 'وصلنا البلاغ');
  });
}

class Loading extends StatelessWidget {
  const Loading({super.key});
  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}
