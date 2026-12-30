import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'board.dart';
import 'card.dart';
import 'data.dart';
import 'ui.dart';

class GuestScreen extends StatefulWidget {
  const GuestScreen({super.key});
  @override
  State<GuestScreen> createState() => _GuestScreenState();
}

class _GuestScreenState extends State<GuestScreen> {
  final stream = db.collection('posts').orderBy('createdAt', descending: true).limit(50).snapshots();
  int index = 0;

  Widget posts() => StreamBuilder(
        stream: stream,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('${snap.error}'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final now = Timestamp.now();
          final docs = snap.data!.docs
              .where((d) => (d['expiresAt'] as Timestamp).compareTo(now) > 0)
              .toList();
          if (docs.isEmpty) return const Center(child: Text('ما كاين حتى إعلان دابا'));
          return ListView(children: [
            for (final d in docs)
              PostCard(
                    owner: d.id,
                post: d.data(),
                actionLabel: 'صاوب حساب باش تنضم',
                onAction: () => Navigator.pop(context),
              ),
          ]);
        },
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(index == 0 ? 'الإعلانات · $gameName' : 'جرب اللوحة'), actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text('صاوب حساب')),
        ]),
        body: index == 0 ? posts() : const SingleChildScrollView(child: DemoBoard()),
        bottomNavigationBar: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (i) => setState(() => index = i),
          destinations: const [
            NavigationDestination(icon: AppIcon('search'), label: 'الإعلانات'),
            NavigationDestination(icon: AppIcon('tactics'), label: 'اللوحة'),
          ],
        ),
      );
}
