import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'data.dart';

/// عدد المحادثات الخاصة اللي ما تقراتش
class UnreadBadge extends StatefulWidget {
  final Widget child;
  const UnreadBadge({super.key, required this.child});
  @override
  State<UnreadBadge> createState() => _UnreadBadgeState();
}

class _UnreadBadgeState extends State<UnreadBadge> {
  final stream = db.collection('dms').where('members', arrayContains: uid).snapshots();

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: stream,
        builder: (context, snap) {
          final count = (snap.data?.docs ?? []).where((d) {
            final seen = (d.data()['seen'] as Map?)?[uid] as Timestamp?;
            return d['lastBy'] != uid &&
                (seen == null || seen.compareTo(d['lastAt'] as Timestamp) < 0);
          }).length;
          return Badge(isLabelVisible: count > 0, label: Text('$count'), child: widget.child);
        },
      );
}

/// عدد طلبات الانضمام (للقائد)
class RequestsBadge extends StatefulWidget {
  final Widget child;
  const RequestsBadge({super.key, required this.child});
  @override
  State<RequestsBadge> createState() => _RequestsBadgeState();
}

class _RequestsBadgeState extends State<RequestsBadge> {
  StreamSubscription? squads;
  StreamSubscription? requests;
  StreamSubscription? invites;
  int count = 0;
  int invited = 0;

  @override
  void initState() {
    super.initState();
    invites = db.collection('invites').where('to', isEqualTo: uid).snapshots().listen((s) {
      if (mounted) setState(() => invited = s.docs.length);
    }, onError: (_) {});
    squads = db
        .collection('squads')
        .where('leaderId', isEqualTo: uid)
        .limit(1)
        .snapshots()
        .listen((s) {
      requests?.cancel();
      requests = null;
      if (s.docs.isEmpty) {
        if (mounted) setState(() => count = 0);
        return;
      }
      requests = s.docs.first.reference.collection('requests').snapshots().listen((r) {
        if (mounted) setState(() => count = r.docs.length);
      }, onError: (_) {});
    }, onError: (_) {});
  }

  @override
  void dispose() {
    invites?.cancel();
    squads?.cancel();
    requests?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Badge(
          isLabelVisible: count + invited > 0,
          label: Text('${count + invited}'),
          child: widget.child);
}
