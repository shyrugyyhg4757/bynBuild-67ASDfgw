import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const kAppName = 'أسطورة كرافت';
const kAppVersion = '1.2.0';
const kGreen = Color(0xFF2E7D32);
const kLightGreen = Color(0xFF66BB6A);

class Cat {
  final String key;
  final String title;
  final IconData icon;
  final List<String> exts;
  final bool loaders; // ask for Fabric/Forge/... on upload and show filter
  const Cat({required this.key, required this.title, required this.icon, required this.exts, this.loaders = false});
}

class Edition {
  final String key;
  final String title;
  final String subtitle;
  final String hint;
  final IconData icon;
  final List<Cat> cats;
  const Edition({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.hint,
    required this.icon,
    required this.cats,
  });
}

const kLoaders = <(String, String)>[
  ('fabric', 'Fabric'),
  ('forge', 'Forge'),
  ('neoforge', 'NeoForge'),
  ('quilt', 'Quilt'),
];

const javaEdition = Edition(
  key: 'java',
  title: 'جافا',
  subtitle: 'ماينكرافت جافا للحاسوب واللانشرات',
  hint: 'انسخ الملف إلى مجلد mods أو resourcepacks أو shaderpacks داخل اللانشر الذي تستخدمه.',
  icon: Icons.computer,
  cats: [
    Cat(key: 'mods', title: 'Mods', icon: Icons.extension, exts: ['jar', 'zip'], loaders: true),
    Cat(key: 'resourcepacks', title: 'Resource Packs', icon: Icons.texture, exts: ['zip']),
    Cat(key: 'shaders', title: 'Shaders', icon: Icons.wb_sunny, exts: ['zip']),
  ],
);

const bedrockEdition = Edition(
  key: 'bedrock',
  title: 'بيدروك',
  subtitle: 'ماينكرافت بيدروك للجوال والويندوز',
  hint: 'افتح الملف من مدير الملفات واختر ماينكرافت لاستيراده.',
  icon: Icons.phone_android,
  cats: [
    Cat(key: 'mods', title: 'Mods', icon: Icons.extension, exts: ['mcpack', 'mcaddon', 'zip']),
    Cat(key: 'resourcepacks', title: 'Resource Packs', icon: Icons.texture, exts: ['mcpack', 'mcaddon', 'zip']),
    Cat(key: 'shaders', title: 'Shaders', icon: Icons.wb_sunny, exts: ['mcpack', 'zip']),
  ],
);

const editions = [javaEdition, bedrockEdition];

/// Account picture, or the first letter of the email when no picture is set.
Widget userAvatar({String? b64, required String email, double radius = 28, Color? color}) {
  if (b64 != null && b64.isNotEmpty) {
    return CircleAvatar(radius: radius, backgroundImage: MemoryImage(base64Decode(b64)));
  }
  final t = email.trim();
  final letter = t.isEmpty ? '?' : t.substring(0, 1).toUpperCase();
  return CircleAvatar(
    radius: radius,
    backgroundColor: color ?? kGreen,
    child: Text(
      letter,
      style: TextStyle(color: Colors.white, fontSize: radius * .9, fontWeight: FontWeight.bold),
    ),
  );
}

/// Local-only settings on this phone.
class Prefs {
  static Future<bool> notificationsEnabled() async =>
      (await SharedPreferences.getInstance()).getBool('notif_enabled') ?? true;

  static Future<void> setNotificationsEnabled(bool v) async {
    await (await SharedPreferences.getInstance()).setBool('notif_enabled', v);
  }
}
