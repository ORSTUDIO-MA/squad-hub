import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'data.dart';
import 'ui.dart';

/// دائرة فيها التصويرة، ولا أول حرف
class Avatar extends StatelessWidget {
  final String name;
  final String? photo;
  final double size;
  const Avatar({super.key, required this.name, this.photo, this.size = 44});

  @override
  Widget build(BuildContext context) {
    Uint8List? bytes;
    if (photo != null && photo!.isNotEmpty) {
      try {
        bytes = base64Decode(photo!);
      } on FormatException {
        bytes = null;
      }
    }
    final letter = Center(
        child: Text(name.isEmpty ? '?' : name.characters.first.toUpperCase(),
            style: TextStyle(fontSize: size * .42, fontWeight: FontWeight.w900)));
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(2),
      decoration: const BoxDecoration(shape: BoxShape.circle, gradient: brand),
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
  late var user = db.doc('users/${widget.id}').get();

  @override
  void didUpdateWidget(UserAvatar old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id) user = db.doc('users/${widget.id}').get();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: user,
        builder: (context, snap) => Avatar(
            name: widget.name,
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
  await guard(context, () => db.doc('users/$uid').update({'photo': photo}));
}
