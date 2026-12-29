import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'data.dart';
import 'ui.dart';

class ProfileScreen extends StatefulWidget {
  final Map<String, dynamic>? me;
  const ProfileScreen({super.key, this.me});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final form = GlobalKey<FormState>();
  late final fields = {
    for (final k in ['name', 'gameId', 'country', 'lang'])
      k: TextEditingController(text: widget.me?[k] as String? ?? ''),
  };
  late String role = widget.me?['role'] as String? ?? roles.first;
  late String level = widget.me?['level'] as String? ?? levels.first;

  static const labels = {
    'name': 'السمية فاللعبة',
    'gameId': 'ID ديال اللعبة',
    'country': 'البلد',
    'lang': 'اللغة',
  };

  @override
  void dispose() {
    for (final c in fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    await guard(context, () async {
      await db.doc('users/$uid').set({
        for (final e in fields.entries) e.key: e.value.text.trim(),
        'role': role,
        'level': level,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      // أول مرة: ProfileGate كيبدل الشاشة بوحدو
      if (mounted && widget.me != null) toast(context, 'تسجل البروفايل');
    });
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

  Widget dropdown(String label, String value, List<String> items, ValueChanged<String> onChanged) =>
      DropdownButtonFormField<String>(
        value: value,
        decoration: InputDecoration(labelText: label),
        items: [for (final i in items) DropdownMenuItem(value: i, child: Text(i))],
        onChanged: (v) => setState(() => onChanged(v!)),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('البروفايل'), actions: [
          IconButton(
              tooltip: 'خروج',
              icon: const AppIcon('logout'),
              onPressed: () => FirebaseAuth.instance.signOut()),
        ]),
        body: Form(
          key: form,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              const AppIcon('profile', size: 88),
              const SizedBox(height: 16),
              for (final e in fields.entries)
                TextFormField(
                  controller: e.value,
                  maxLength: 30,
                  decoration: InputDecoration(labelText: labels[e.key]),
                  validator: (v) => (v ?? '').trim().isEmpty ? 'ضروري' : null,
                ),
              dropdown('الرول', role, roles, (v) => role = v),
              dropdown('المستوى', level, levels, (v) => level = v),
              const SizedBox(height: 24),
              GradientButton(label: 'حفظ', icon: 'save', onPressed: save),
              if (widget.me != null)
                TextButton(onPressed: deleteAccount, child: const Text('مسح الحساب')),
            ]),
          ),
        ),
      );
}
