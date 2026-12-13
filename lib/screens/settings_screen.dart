import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../api.dart';
import '../data.dart';

class SettingsScreen extends StatefulWidget {
  final User user;
  final VoidCallback onLogout;
  const SettingsScreen({super.key, required this.user, required this.onLogout});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late User _user = widget.user;
  late final TextEditingController _nameCtrl = TextEditingController(text: _user.name);
  bool _notif = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    Prefs.notificationsEnabled().then((v) {
      if (mounted) setState(() => _notif = v);
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _run(Future<void> Function() task) async {
    setState(() => _busy = true);
    try {
      await task();
    } on ApiException catch (e) {
      _snack(e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeAvatar() async {
    final res = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
    final bytes = res?.files.single.bytes;
    if (bytes == null) return;
    if (bytes.length > 1024 * 1024) {
      _snack('الصورة كبيرة، اختر صورة أقل من 1 ميغابايت');
      return;
    }
    await _run(() async {
      final u = await Api.updateMe(avatarB64: base64Encode(bytes));
      if (mounted) setState(() => _user = u);
      _snack('تم تحديث صورة الحساب');
    });
  }

  Future<void> _saveName() async {
    final n = _nameCtrl.text.trim();
    if (n.isEmpty) {
      _snack('الاسم لا يمكن أن يكون فارغاً');
      return;
    }
    await _run(() async {
      final u = await Api.updateMe(name: n);
      if (mounted) setState(() => _user = u);
      _snack('تم حفظ الاسم');
    });
  }

  Future<void> _toggleNotif(bool v) async {
    await Prefs.setNotificationsEnabled(v);
    if (mounted) setState(() => _notif = v);
  }

  Future<void> _clearNotif() async {
    await _run(() async {
      await Api.clearNotices();
      _snack('تم مسح الإشعارات');
    });
  }

  Future<void> _logout() async {
    // Close pushed screens first, then let the root show the login screen.
    Navigator.of(context).popUntil((r) => r.isFirst);
    widget.onLogout();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: AbsorbPointer(
        absorbing: _busy,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: GestureDetector(
                onTap: _changeAvatar,
                child: Stack(
                  children: [
                    userAvatar(b64: _user.avatarB64, email: _user.email, radius: 48, color: kLightGreen),
                    const Positioned(
                      bottom: 0,
                      left: 0,
                      child: CircleAvatar(
                        radius: 15,
                        backgroundColor: kGreen,
                        child: Icon(Icons.camera_alt, color: Colors.white, size: 16),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Center(child: Text('@${_user.username}', style: TextStyle(color: Colors.grey[700]))),
            const SizedBox(height: 24),
            const Text('الحساب', style: TextStyle(fontWeight: FontWeight.bold, color: kGreen)),
            const SizedBox(height: 8),
            TextField(
              controller: _nameCtrl,
              decoration: InputDecoration(
                labelText: 'الاسم',
                prefixIcon: const Icon(Icons.badge),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
            const SizedBox(height: 10),
            FilledButton(onPressed: _saveName, child: const Text('حفظ الاسم')),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.email_outlined),
              title: const Text('البريد الإلكتروني'),
              subtitle: Text(_user.email),
            ),
            const Divider(height: 32),
            const Text('الإشعارات', style: TextStyle(fontWeight: FontWeight.bold, color: kGreen)),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeColor: kGreen,
              title: const Text('تفعيل الإشعارات'),
              subtitle: const Text('تنبيه عند رفع ملف جديد من أي مستخدم'),
              value: _notif,
              onChanged: _toggleNotif,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.notifications_outlined),
              title: const Text('عرض الإشعارات'),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const NotificationsScreen()),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.delete_sweep_outlined),
              title: const Text('مسح كل الإشعارات'),
              onTap: _clearNotif,
            ),
            const Divider(height: 32),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.info_outline),
              title: const Text('عن التطبيق'),
              subtitle: Text('الإصدار $kAppVersion'),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: Colors.red, minimumSize: const Size.fromHeight(48)),
              onPressed: _logout,
              icon: const Icon(Icons.logout),
              label: const Text('تسجيل الخروج'),
            ),
          ],
        ),
      ),
    );
  }
}
