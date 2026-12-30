import 'package:flutter/material.dart';

import 'ui.dart';

const countries = [
  '🇲🇦 المغرب', '🇩🇿 الجزائر', '🇹🇳 تونس', '🇱🇾 ليبيا', '🇲🇷 موريتانيا', '🇪🇬 مصر',
  '🇸🇦 السعودية', '🇦🇪 الإمارات', '🇶🇦 قطر', '🇰🇼 الكويت', '🇮🇶 العراق', '🇯🇴 الأردن',
  '🇫🇷 فرنسا', '🇪🇸 إسبانيا', '🌍 بلاد أخرى',
];
const languages = ['الدارجة', 'العربية', 'Français', 'English', 'Español', 'Tamazight'];
const playTimes = ['الصباح', 'العشية', 'الليل', 'الويكاند', 'أي وقت'];
const modes = ['Battle Royale', 'Clash Squad', 'Ranked', 'Tournoi'];

const traitList = [
  'كنهدر فالميكرو', 'هادئ', 'قيادي', 'هجومي', 'دفاعي', 'كنتدرب يومياً', 'باغي بطولات', 'غير للمتعة',
];

const squadGoals = ['رانكد', 'بطولات', 'تدريب يومي', 'للمتعة'];

/// اختيار بضغطة وحدة
class Choices extends StatelessWidget {
  final String title;
  final String icon;
  final List<String> items;
  final String? value;
  final ValueChanged<String> onChanged;
  const Choices(
      {super.key,
      required this.title,
      required this.icon,
      required this.items,
      required this.value,
      required this.onChanged});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            AppIcon(icon, size: 20),
            const SizedBox(width: 8),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final i in items)
              ChoiceChip(label: Text(i), selected: value == i, onSelected: (_) => onChanged(i)),
          ]),
        ]),
      );
}
