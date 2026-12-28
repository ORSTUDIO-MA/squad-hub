import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'data.dart';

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
              icon: const Icon(Icons.logout),
              onPressed: () => FirebaseAuth.instance.signOut()),
        ]),
        body: Form(
          key: form,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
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
              FilledButton(onPressed: save, child: const Text('حفظ')),
            ]),
          ),
        ),
      );
}
