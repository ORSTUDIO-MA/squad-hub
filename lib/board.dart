import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'data.dart';
import 'perks.dart';
import 'ui.dart';

const colors = [Colors.red, Colors.blue, Colors.green, Colors.yellow, Colors.white];
const tools = {
  'pen': '✏️',
  'arrow': '➡️',
  'line': '➖',
  'circle': '⭕',
  'eraser': '🧽',
  'player': '🧍',
  'enemy': '☠️',
  'car': '🚗',
  'loot': '🎒',
  'drop': '📦',
  'rally': '🚩',
};
Widget toolLabel(String key) {
  const icons = {'pen': 'draw', 'eraser': 'delete'};
  final icon = icons[key];
  return icon == null ? Text(tools[key]!) : AppIcon(icon, size: 20);
}

const shapes = ['pen', 'arrow', 'line', 'circle'];

/// النقط كتسجل بين 0 و 1 باش اللوحة تبان بحال بحال فكل تيليفون
class BoardScreen extends StatefulWidget {
  final DocumentReference<Map<String, dynamic>> squadRef;
  const BoardScreen({super.key, required this.squadRef});
  @override
  State<BoardScreen> createState() => _BoardScreenState();
}

class _BoardScreenState extends State<BoardScreen> {
  late final squadStream = widget.squadRef.snapshots();
  late final strokes = widget.squadRef.collection('strokes');
  late final plans = widget.squadRef.collection('plans');
  late final strokeStream = strokes.orderBy('at').snapshots();

  String tool = 'pen';
  int color = 0;
  List<Offset> draft = [];
  List<QueryDocumentSnapshot<Map<String, dynamic>>> docs = [];

  Map<String, dynamic> stroke(String name) => {
        'uid': uid,
        'name': name,
        'tool': tool,
        'color': colors[color].value,
        'p': [for (final o in draft) ...[o.dx, o.dy]],
        'at': Timestamp.now(),
      };

  static List<Offset> points(Map<String, dynamic> s) {
    final p = List<num>.from(s['p'] as List);
    return [for (var i = 0; i + 1 < p.length; i += 2) Offset(p[i].toDouble(), p[i + 1].toDouble())];
  }

  static double segment(Offset p, Offset a, Offset b) {
    final ab = b - a;
    if (ab.distanceSquared == 0) return (p - a).distance;
    final t = (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / ab.distanceSquared).clamp(0.0, 1.0);
    return (p - (a + ab * t)).distance;
  }

  static bool hit(Map<String, dynamic> s, Offset at) {
    final p = points(s);
    if (p.isEmpty) return false;
    if (s['tool'] == 'circle') {
      return ((at - p.first).distance - (p.last - p.first).distance).abs() < .03;
    }
    if (p.length == 1) return (at - p.first).distance < .04;
    for (var i = 1; i < p.length; i++) {
      if (segment(at, p[i - 1], p[i]) < .03) return true;
    }
    return false;
  }

  void erase(Offset at, bool leader) {
    for (final d in docs) {
      if ((leader || d['uid'] == uid) && hit(d.data(), at)) {
        guard(context, () => d.reference.delete());
      }
    }
  }

  void move(Offset at, bool leader) {
    if (tool == 'eraser') {
      erase(at, leader);
    } else if (tool == 'pen') {
      if (draft.isEmpty || (at - draft.last).distance > .006) setState(() => draft.add(at));
    } else if (shapes.contains(tool)) {
      setState(() => draft = [draft.isEmpty ? at : draft.first, at]);
    } else {
      draft = [at];
    }
  }

  void end(String name) {
    if (draft.isNotEmpty) {
      final data = stroke(name);
      guard(context, () => strokes.add(data));
    }
    setState(() => draft = []);
  }

  void undo() {
    final mine = docs.where((d) => d['uid'] == uid);
    if (mine.isNotEmpty) guard(context, () => mine.last.reference.delete());
  }

  Future<void> savePlan() async {
    await guard(context, () async {
      final saved = await plans.get();
      if (!mounted) return;
      final max = boardLimits[Perks.of(uid)]!;
      if (saved.docs.length >= max) {
        toast(context, 'وصلتي لـ $max خطط');
        return;
      }
      await plans.add({
        'title': 'خطة ${saved.docs.length + 1}',
        'strokes': [for (final d in docs) d.data()],
        'at': FieldValue.serverTimestamp(),
      });
      if (mounted) toast(context, 'تسجلت الخطة');
    });
  }

  /// القائد فقط: كيبدل اللوحة بالخطة المحفوظة
  Future<void> openPlan() async {
    await guard(context, () async {
      final saved = await plans.get();
      if (!mounted) return;
      final plan = await showDialog<QueryDocumentSnapshot<Map<String, dynamic>>>(
        context: context,
        builder: (context) => SimpleDialog(title: const Text('الخطط المحفوظة'), children: [
          for (final p in saved.docs)
            ListTile(
              title: Text('${p['title']}'),
              onTap: () => Navigator.pop(context, p),
              trailing: IconButton(
                  icon: const Icon(Icons.delete),
                  onPressed: () {
                    p.reference.delete();
                    Navigator.pop(context);
                  }),
            ),
        ]),
      );
      if (plan == null) return;
      final batch = db.batch();
      for (final d in docs) {
        batch.delete(d.reference);
      }
      for (final s in plan['strokes'] as List) {
        batch.set(strokes.doc(), {...Map<String, dynamic>.from(s as Map), 'uid': uid});
      }
      await batch.commit();
    });
  }

  void clear() => guard(context, () {
        final batch = db.batch();
        for (final d in docs) {
          batch.delete(d.reference);
        }
        return batch.commit();
      });

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: squadStream,
        builder: (context, squadSnap) {
          final squad = squadSnap.data?.data();
          if (squad == null) return const Loading();
          final leader = squad['leaderId'] == uid;
          final locked = squad['boardLocked'] == true;
          final canDraw = leader || !locked;
          final name = '${(squad['memberNames'] as Map)[uid]}';
          return Scaffold(
            appBar: AppBar(title: Text(locked ? 'اللوحة 🔒' : 'اللوحة'), actions: [
              IconButton(icon: const AppIcon('history'), onPressed: canDraw ? undo : null),
              IconButton(icon: const AppIcon('save'), onPressed: savePlan),
              if (leader) ...[
                IconButton(icon: const AppIcon('image'), onPressed: openPlan),
                IconButton(
                    icon: AppIcon(locked ? 'lock' : 'unlock'),
                    onPressed: () => guard(
                        context, () => widget.squadRef.update({'boardLocked': !locked}))),
                IconButton(icon: const AppIcon('delete'), onPressed: clear),
              ],
            ]),
            body: Column(children: [
              AspectRatio(
                aspectRatio: 1,
                child: LayoutBuilder(builder: (context, box) {
                  Offset norm(Offset o) => Offset((o.dx / box.maxWidth).clamp(0.0, 1.0),
                      (o.dy / box.maxHeight).clamp(0.0, 1.0));
                  return GestureDetector(
                    onPanStart: canDraw ? (d) => move(norm(d.localPosition), leader) : null,
                    onPanUpdate: canDraw ? (d) => move(norm(d.localPosition), leader) : null,
                    onPanEnd: canDraw ? (_) => end(name) : null,
                    onTapUp: canDraw
                        ? (d) {
                            move(norm(d.localPosition), leader);
                            end(name);
                          }
                        : null,
                    child: StreamBuilder(
                      stream: strokeStream,
                      builder: (context, snap) {
                        docs = snap.data?.docs ?? [];
                        return ClipRect(
                          child: CustomPaint(
                            size: Size.infinite,
                            painter: BoardPainter([
                              for (final d in docs) d.data(),
                              if (draft.isNotEmpty) stroke(name),
                            ]),
                          ),
                        );
                      },
                    ),
                  );
                }),
              ),
              Wrap(alignment: WrapAlignment.center, children: [
                for (final t in tools.entries)
                  ChoiceChip(
                    label: toolLabel(t.key),
                    selected: tool == t.key,
                    onSelected: (_) => setState(() => tool = t.key),
                  ),
              ]),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < colors.length; i++)
                  IconButton(
                    icon: Icon(color == i ? Icons.check_circle : Icons.circle, color: colors[i]),
                    onPressed: () => setState(() => color = i),
                  ),
              ]),
            ]),
          );
        },
      );
}

class BoardPainter extends CustomPainter {
  final List<Map<String, dynamic>> strokes;
  BoardPainter(this.strokes);

  void text(Canvas canvas, String value, Offset at, double size, Color color) {
    final painter = TextPainter(
      text: TextSpan(text: value, style: TextStyle(fontSize: size, color: color)),
      textDirection: TextDirection.rtl,
    )..layout();
    painter.paint(canvas, at - Offset(painter.width / 2, painter.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF0D1240));
    final grid = Paint()..color = Colors.white12;
    for (var i = 1; i < 8; i++) {
      final x = size.width * i / 8, y = size.height * i / 8;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    for (final s in strokes) {
      final color = Color(s['color'] as int);
      final paint = Paint()
        ..color = color
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      final p = [
        for (final o in _BoardScreenState.points(s)) Offset(o.dx * size.width, o.dy * size.height)
      ];
      if (p.isEmpty) continue;
      final tool = s['tool'] as String;
      if (!shapes.contains(tool)) {
        text(canvas, tools[tool] ?? '?', p.first, 28, color);
      } else if (tool == 'circle') {
        canvas.drawCircle(p.first, (p.last - p.first).distance, paint);
      } else {
        for (var i = 1; i < p.length; i++) {
          canvas.drawLine(p[i - 1], p[i], paint);
        }
        if (tool == 'arrow' && p.length > 1) {
          final angle = (p.last - p.first).direction;
          for (final side in [-1, 1]) {
            canvas.drawLine(p.last, p.last - Offset.fromDirection(angle + side * pi / 7, 14), paint);
          }
        }
      }
      text(canvas, '${s['name']}', p.first - const Offset(0, 20), 11, color);
    }
  }

  @override
  bool shouldRepaint(BoardPainter old) => true;
}

/// لوحة تجريبية للضيف: الرسم كيبقى فالتيليفون وما كيتسجلش
class DemoBoard extends StatefulWidget {
  const DemoBoard({super.key});
  @override
  State<DemoBoard> createState() => _DemoBoardState();
}

class _DemoBoardState extends State<DemoBoard> {
  final List<Map<String, dynamic>> items = [];
  List<Offset> draft = [];
  String tool = 'pen';
  int color = 0;

  Map<String, dynamic> get stroke => {
        'name': 'ضيف',
        'tool': tool,
        'color': colors[color].value,
        'p': [for (final o in draft) ...[o.dx, o.dy]],
      };

  void move(Offset at) => setState(() {
        if (tool == 'pen') {
          draft.add(at);
        } else if (shapes.contains(tool)) {
          draft = [draft.isEmpty ? at : draft.first, at];
        } else {
          draft = [at];
        }
      });

  void end() => setState(() {
        if (draft.isNotEmpty) items.add(stroke);
        draft = [];
      });

  @override
  Widget build(BuildContext context) => Column(children: [
        AspectRatio(
          aspectRatio: 1,
          child: LayoutBuilder(builder: (context, box) {
            Offset norm(Offset o) => Offset((o.dx / box.maxWidth).clamp(0.0, 1.0),
                (o.dy / box.maxHeight).clamp(0.0, 1.0));
            return GestureDetector(
              onPanStart: (d) => move(norm(d.localPosition)),
              onPanUpdate: (d) => move(norm(d.localPosition)),
              onPanEnd: (_) => end(),
              onTapUp: (d) {
                move(norm(d.localPosition));
                end();
              },
              child: ClipRect(
                child: CustomPaint(
                  size: Size.infinite,
                  painter: BoardPainter([...items, if (draft.isNotEmpty) stroke]),
                ),
              ),
            );
          }),
        ),
        Wrap(alignment: WrapAlignment.center, children: [
          for (final t in tools.entries)
            if (t.key != 'eraser')
              ChoiceChip(
                label: toolLabel(t.key),
                selected: tool == t.key,
                onSelected: (_) => setState(() => tool = t.key),
              ),
        ]),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < colors.length; i++)
            IconButton(
              icon: Icon(color == i ? Icons.check_circle : Icons.circle, color: colors[i]),
              onPressed: () => setState(() => color = i),
            ),
          IconButton(
            icon: const Icon(Icons.undo),
            onPressed: () => setState(() {
              if (items.isNotEmpty) items.removeLast();
            }),
          ),
        ]),
      ]);
}
