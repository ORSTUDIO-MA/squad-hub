import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'data.dart';
import 'perks.dart';
import 'ui.dart';

final _decoded = <String, Uint8List?>{};

/// كنفكو التصويرة مرة وحدة
Uint8List? photoBytes(String photo) => _decoded.putIfAbsent(photo, () {
      try {
        return base64Decode(photo);
      } on FormatException {
        return null;
      }
    });

/// دائرة فيها التصويرة، ولا أول حرف
class Avatar extends StatelessWidget {
  final String name;
  final String? photo;
  final double size;
  final String? id;
  final String? frame;
  const Avatar(
      {super.key, required this.name, this.photo, this.size = 44, this.id, this.frame});

  Gradient ring() {
    final plan = Perks.of(id);
    if (planRank[plan]! >= 2) {
      final colors = (allowed(id, frame) ? frames[frame] : null) ?? frames[plan == 'plus' ? 'violet' : 'gold']!;
      return LinearGradient(colors: colors);
    }
    return brand;
  }

  @override
  Widget build(BuildContext context) {
    final bytes = photo == null || photo!.isEmpty ? null : photoBytes(photo!);
    final letter = Center(
        child: Text(name.isEmpty ? '?' : name.characters.first.toUpperCase(),
            style: TextStyle(fontSize: size * .42, fontWeight: FontWeight.w900)));
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(Perks.rank(id) >= 2 ? 4 : 2),
      decoration: BoxDecoration(shape: BoxShape.circle, gradient: ring()),
      child: ClipOval(
        child: ColoredBox(
          color: navy,
          child: bytes == null
              ? letter
              : Image.memory(bytes,
                  fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, __, ___) => letter),
        ),
      ),
    );
  }
}

/// كيجيب تصويرة لاعب من البروفايل ديالو
class UserAvatar extends StatefulWidget {
  final String id;
  final String name;
  final double size;
  const UserAvatar({super.key, required this.id, required this.name, this.size = 44});
  @override
  State<UserAvatar> createState() => _UserAvatarState();
}

class _UserAvatarState extends State<UserAvatar> {
  late var user = db.doc('users/${widget.id}').snapshots();

  @override
  void didUpdateWidget(UserAvatar old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id) user = db.doc('users/${widget.id}').snapshots();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: user,
        builder: (context, snap) => Avatar(
            name: widget.name,
            id: widget.id,
            frame: snap.data?.data()?['frame'] as String?,
            photo: snap.data?.data()?['photo'] as String?,
            size: widget.size),
      );
}

/// اختيار تصويرة وتصغيرها
Future<String?> pickSmallPhoto(BuildContext context) async {
  final file = await ImagePicker()
      .pickImage(source: ImageSource.gallery, maxWidth: 256, maxHeight: 256, imageQuality: 70);
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  if (!context.mounted) return null;
  if (bytes.length > 90000) {
    toast(context, 'التصويرة كبيرة بزاف، اختار وحدة أخرى');
    return null;
  }
  return base64Encode(bytes);
}

Future<void> changePhoto(BuildContext context) async {
  final photo = await pickSmallPhoto(context);
  if (photo == null || !context.mounted) return;
  await guard(context, () async {
    await db.doc('users/$uid').update({'photo': photo});
    await syncPostPhoto(photo);
  });
}

/// الإعلان فيه نسخة من التصويرة: كنحدثوها حتى هي
Future<void> syncPostPhoto(String? photo) async {
  try {
    final post = db.doc('posts/$uid');
    final old = await post.get();
    if (!old.exists || old.data()?['type'] != 'player') return;
    await post.update({
      'photo': photo ?? FieldValue.delete(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  } on FirebaseException catch (_) {}
}
