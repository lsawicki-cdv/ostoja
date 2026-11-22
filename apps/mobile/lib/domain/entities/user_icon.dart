import 'dart:typed_data';

/// A user-chosen icon: PNG images in the cloud's order (light theme only).
class UserIcon {
  const UserIcon({required this.id, required this.images});

  final int id;
  final List<Uint8List> images;
}
