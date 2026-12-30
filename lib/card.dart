import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'avatar.dart';
import 'perks.dart';
import 'ui.dart';

/// بطاقة الإعلان
class PostCard extends StatelessWidget {
  final Map<String, dynamic> post;
  final Widget? menu;
  final String actionLabel;
  final String actionIcon;
  final VoidCallback? onAction;
  final VoidCallback? onMessage;
  final VoidCallback? onProfile;
  final String? owner;
  const PostCard({
    super.key,
    this.owner,
    required this.post,
    this.menu,
    this.actionLabel = '',
    this.actionIcon = 'join',
    this.onAction,
    this.onMessage,
    this.onProfile,
  });

  static const roleIcons = {
    'Rusher': 'lightning',
    'Sniper': 'crosshair',
    'Support': 'support',
    'Leader': 'crown',
  };

  Widget chip(String icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF1C1950),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          AppIcon(icon, size: 16),
          const SizedBox(width: 6),
          Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        ]),
      );

  String get timeLeft {
    final left = (post['expiresAt'] as Timestamp).toDate().difference(DateTime.now());
    if (left.inDays >= 1) return 'باقي ${left.inDays} أيام';
    return 'باقي ${left.inHours} ساعة';
  }

  Widget stat(String icon, String text) => Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(
              color: navy,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: line)),
          child: Column(children: [
            AppIcon(icon, size: 26),
            const SizedBox(height: 4),
            Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final squad = post['type'] == 'squad';
    final name = '${post['name']}';
    final text = '${post['text']}';
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      clipBehavior: Clip.antiAlias,
      decoration: Perks.rank(owner) >= 2
          ? cardBox(planColors[Perks.of(owner)]!).copyWith(boxShadow: [
              BoxShadow(color: planColors[Perks.of(owner)]!.withOpacity(.4), blurRadius: 14)
            ])
          : cardBox(squad ? purple : const Color(0xFF145A8A)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              gradient: LinearGradient(colors: [
            squad ? const Color(0xFF3B1791) : const Color(0xFF0B3A6E),
            panel,
          ])),
          child: Row(children: [
            GestureDetector(
                onTap: onProfile,
                child: Avatar(id: owner, name: name, photo: post['photo'] as String?, size: 56)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                PlanName(owner, name,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                Text(squad ? 'سكواد كيقلب على لاعب' : 'لاعب كيقلب على سكواد',
                    style: const TextStyle(color: cyan, fontSize: 12)),
                Text(timeLeft, style: const TextStyle(color: muted, fontSize: 11)),
              ]),
            ),
            if (menu != null) menu!,
          ]),
        ),
        Padding(
          padding: const EdgeInsets.all(10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              stat(roleIcons[post['role']] ?? 'controller', '${post['role']}'),
              stat('level', '${post['level']}'),
              stat('map_pin', '${post['country']}'),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (post['mode'] != null) chip('tactics', '${post['mode']}'),
              if (post['time'] != null) chip('history', '${post['time']}'),
              if (post['mic'] == true) chip('support', 'الميكرو ضروري'),
            ]),
            if (text.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(text, style: const TextStyle(height: 1.5)),
              ),
            if (onAction != null || onMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(children: [
                  if (onAction != null)
                    Expanded(
                        child: GradientButton(
                            label: actionLabel, icon: actionIcon, onPressed: onAction)),
                  if (onMessage != null)
                    IconButton.outlined(
                        tooltip: 'راسل',
                        onPressed: onMessage,
                        icon: const AppIcon('chat', size: 28)),
                ]),
              ),
          ]),
        ),
      ]),
    );
  }
}
