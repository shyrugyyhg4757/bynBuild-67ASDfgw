import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../api.dart';
import '../data.dart';

class AuthScreen extends StatefulWidget {
  final void Function(User user) onLogin;
  const AuthScreen({super.key, required this.onLogin});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _idCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _userCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _pass2Ctrl = TextEditingController();
  bool _register = false;
  bool _busy = false;
  String? _avatarB64;

  @override
  void dispose() {
    for (final c in [_idCtrl, _nameCtrl, _userCtrl, _emailCtrl, _passCtrl, _pass2Ctrl]) {
      c.dispose();
    }
    super.dispose();
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _pickAvatar() async {
    try {
      final res = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
      final bytes = res?.files.single.bytes;
      if (bytes == null) return;
      if (bytes.length > 1024 * 1024) {
        _snack('الصورة كبيرة، اختر صورة أقل من 1 ميغابايت');
        return;
      }
      setState(() => _avatarB64 = base64Encode(bytes));
    } catch (_) {
      _snack('تعذّر اختيار الصورة');
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final User user;
      if (_register) {
        user = await Api.register(
          name: _nameCtrl.text.trim(),
          username: _userCtrl.text.trim(),
          email: _emailCtrl.text.trim(),
          password: _passCtrl.text,
          avatarB64: _avatarB64,
        );
      } else {
        user = await Api.login(_idCtrl.text.trim(), _passCtrl.text);
      }
      if (mounted) widget.onLogin(user);
    } on ApiException catch (e) {
      _snack(e.message);
    } catch (e) {
      _snack('حدث خطأ: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _required(String? v) => (v == null || v.trim().isEmpty) ? 'هذا الحقل مطلوب' : null;

  String? _email(String? v) {
    final r = _required(v);
    if (r != null) return r;
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v!.trim()) ? null : 'بريد إلكتروني غير صحيح';
  }

  String? _pass(String? v) => (v == null || v.length < 6) ? 'كلمة السر 6 أحرف على الأقل' : null;

  String? _pass2(String? v) => v != _passCtrl.text ? 'كلمة السر غير متطابقة' : null;

  Widget _field(
    TextEditingController c,
    String label,
    IconData icon, {
    String? Function(String?)? validator,
    bool obscure = false,
    TextInputType? type,
    ValueChanged<String>? onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: c,
        obscureText: obscure,
        keyboardType: type,
        validator: validator,
        onChanged: onChanged,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _form,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset('assets/icon.png', width: 96, height: 96),
                    const SizedBox(height: 8),
                    Text(
                      kAppName,
                      style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: kGreen),
                    ),
                    Text(
                      _register ? 'أنشئ حسابك' : 'سجّل الدخول للمتابعة',
                      style: TextStyle(color: Colors.grey[700]),
                    ),
                    const SizedBox(height: 24),
                    if (_register) ...[
                      GestureDetector(
                        onTap: _pickAvatar,
                        child: Stack(
                          children: [
                            _avatarB64 != null
                                ? CircleAvatar(
                                    radius: 44,
                                    backgroundImage: MemoryImage(base64Decode(_avatarB64!)),
                                  )
                                : userAvatar(email: _emailCtrl.text, radius: 44),
                            const Positioned(
                              bottom: 0,
                              left: 0,
                              child: CircleAvatar(
                                radius: 14,
                                backgroundColor: Colors.white,
                                child: Icon(Icons.add_a_photo, color: kGreen, size: 16),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text('صورة الحساب (اختيارية)', style: TextStyle(fontSize: 12)),
                      const SizedBox(height: 16),
                      _field(_nameCtrl, 'الاسم', Icons.badge, validator: _required),
                      _field(_userCtrl, 'اسم المستخدم', Icons.person, validator: _required),
                      _field(
                        _emailCtrl,
                        'البريد الإلكتروني',
                        Icons.email,
                        validator: _email,
                        type: TextInputType.emailAddress,
                        onChanged: (_) => setState(() {}),
                      ),
                      _field(_passCtrl, 'كلمة السر', Icons.lock, validator: _pass, obscure: true),
                      _field(_pass2Ctrl, 'تأكيد كلمة السر', Icons.lock_outline, validator: _pass2, obscure: true),
                    ] else ...[
                      _field(_idCtrl, 'اسم المستخدم أو البريد', Icons.person, validator: _required),
                      _field(_passCtrl, 'كلمة السر', Icons.lock, validator: _required, obscure: true),
                    ],
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: FilledButton(
                        onPressed: _busy ? null : _submit,
                        child: _busy
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                              )
                            : Text(_register ? 'إنشاء الحساب' : 'تسجيل الدخول'),
                      ),
                    ),
                    TextButton(
                      onPressed: _busy ? null : () => setState(() => _register = !_register),
                      child: Text(_register ? 'عندي حساب بالفعل' : 'ليس لديك حساب؟ أنشئ حساباً'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
