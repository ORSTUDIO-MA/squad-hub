import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'ui.dart';

/// بطاقة الإعلان
class PostCard extends StatelessWidget {
  final Map<String, dynamic> post;
  final Widget? menu;
  final String actionLabel;
  final String actionIcon;
  final VoidCallback? onAction;
  final VoidCallback? onMessage;
  const PostCard({
    super.key,
    required this.post,
    this.menu,
    this.actionLabel = '',
    this.actionIcon = 'join',
    this.onAction,
    this.onMessage,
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

  @override
  Widget build(BuildContext context) {
    final squad = post['type'] == 'squad';
    final name = '${post['name']}';
    final text = '${post['text']}';
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: squad ? purple : line),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: cyan.withOpacity(.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: cyan),
            ),
            child: Text(name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                style: const TextStyle(color: cyan, fontSize: 22, fontWeight: FontWeight.w900)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              Text(squad ? 'سكواد كيقلب على لاعب' : 'لاعب كيقلب على سكواد',
                  style: const TextStyle(color: muted, fontSize: 12)),
            ]),
          ),
          if (menu != null) menu!,
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          chip(roleIcons[post['role']] ?? 'controller', '${post['role']}'),
          chip('level', '${post['level']}'),
          chip('map_pin', '${post['country']}'),
          if (post['mode'] != null) chip('tactics', '${post['mode']}'),
          if (post['time'] != null) chip('history', '${post['time']}'),
          if (post['mic'] == true) chip('support', 'الميكرو ضروري'),
        ]),
        if (text.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(text, style: const TextStyle(height: 1.5)),
          ),
        const SizedBox(height: 12),
        Row(children: [
          const Icon(Icons.schedule, size: 14, color: muted),
          const SizedBox(width: 4),
          Text(timeLeft, style: const TextStyle(color: muted, fontSize: 12)),
          const Spacer(),
          if (onMessage != null)
            IconButton(
                tooltip: 'راسل', onPressed: onMessage, icon: const AppIcon('chat', size: 28)),
          if (onAction != null)
            GradientButton(label: actionLabel, icon: actionIcon, onPressed: onAction),
        ]),
      ]),
    );
  }
}
