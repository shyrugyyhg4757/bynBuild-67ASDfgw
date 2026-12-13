import 'dart:async';

import 'package:flutter/material.dart';
import '../api.dart';
import '../data.dart';
import '../widgets/wave.dart';
import 'items_screen.dart';
import 'notifications_screen.dart';
import 'settings_screen.dart';

class PlatformScreen extends StatefulWidget {
  final User user;
  final VoidCallback onLogout;
  const PlatformScreen({super.key, required this.user, required this.onLogout});

  @override
  State<PlatformScreen> createState() => _PlatformScreenState();
}

class _PlatformScreenState extends State<PlatformScreen> {
  late User _user = widget.user;
  int _unread = 0;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _checkNotices();
    _poll = Timer.periodic(const Duration(seconds: 30), (_) => _checkNotices());
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _checkNotices() async {
    try {
      final enabled = await Prefs.notificationsEnabled();
      final n = await Api.notifications();
      if (mounted) setState(() => _unread = enabled ? n.unread : 0);
    } catch (_) {}
  }

  Future<void> _refreshUser() async {
    final u = await Api.me();
    if (u != null && mounted) setState(() => _user = u);
  }

  Future<void> _openSettings() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => SettingsScreen(user: _user, onLogout: widget.onLogout)),
    );
    _refreshUser();
    _checkNotices();
  }

  Future<void> _openNotifications() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen()));
    _checkNotices();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(kAppName),
        actions: [
          IconButton(
            tooltip: 'الإشعارات',
            onPressed: _openNotifications,
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.notifications_none),
                if (_unread > 0)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: CircleAvatar(
                      radius: 8,
                      backgroundColor: Colors.red,
                      child: Text('$_unread', style: const TextStyle(fontSize: 10, color: Colors.white)),
                    ),
                  ),
              ],
            ),
          ),
          IconButton(tooltip: 'الإعدادات', icon: const Icon(Icons.settings), onPressed: _openSettings),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          WaveHeader(
            height: 230,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 42,
                  backgroundColor: Colors.white,
                  child: userAvatar(b64: _user.avatarB64, email: _user.email, radius: 39, color: kLightGreen),
                ),
                const SizedBox(height: 12),
                Text(
                  'مرحباً ${_user.name}',
                  style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                ),
                Text('@${_user.username}', style: const TextStyle(color: Colors.white70)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('اختر نسخة ماينكرافت', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                for (final e in editions)
                  Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(16),
                      leading: CircleAvatar(
                        radius: 26,
                        backgroundColor: kLightGreen.withOpacity(.2),
                        child: Icon(e.icon, color: kGreen, size: 28),
                      ),
                      title: Text(e.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(e.subtitle),
                      trailing: const Icon(Icons.chevron_left),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => CategoriesScreen(user: _user, edition: e),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class CategoriesScreen extends StatelessWidget {
  final User user;
  final Edition edition;
  const CategoriesScreen({super.key, required this.user, required this.edition});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(edition.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final c in edition.cats)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                contentPadding: const EdgeInsets.all(12),
                leading: CircleAvatar(
                  backgroundColor: kLightGreen.withOpacity(.2),
                  child: Icon(c.icon, color: kGreen),
                ),
                title: Text(c.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('رفع وبحث وتحميل'),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ItemsScreen(user: user, edition: edition, cat: c),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
