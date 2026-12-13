import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'config.dart';

class ApiException implements Exception {
  final String message;
  final int status; // 0 = no connection
  ApiException(this.message, {this.status = 0});
  @override
  String toString() => message;
}

class User {
  final String username;
  final String name;
  final String email;
  final String? avatarB64;
  const User({required this.username, required this.name, required this.email, this.avatarB64});
  factory User.fromJson(Map<String, dynamic> j) => User(
        username: j['username'] as String,
        name: j['name'] as String,
        email: j['email'] as String,
        avatarB64: j['avatarB64'] as String?,
      );
}

class Item {
  final String id;
  final String name;
  final String edition;
  final String cat;
  final String? loader;
  final int size;
  final String uploader;
  final int addedAt;
  const Item({
    required this.id,
    required this.name,
    required this.edition,
    required this.cat,
    required this.loader,
    required this.size,
    required this.uploader,
    required this.addedAt,
  });
  factory Item.fromJson(Map<String, dynamic> j) => Item(
        id: j['id'] as String,
        name: j['name'] as String,
        edition: j['edition'] as String,
        cat: j['cat'] as String,
        loader: j['loader'] as String?,
        size: j['size'] as int,
        uploader: j['uploader'] as String,
        addedAt: j['addedAt'] as int,
      );
}

class Notice {
  final String id;
  final String title;
  final String body;
  final int at;
  final bool read;
  const Notice({required this.id, required this.title, required this.body, required this.at, required this.read});
  factory Notice.fromJson(Map<String, dynamic> j) => Notice(
        id: j['id'] as String,
        title: j['title'] as String,
        body: j['body'] as String,
        at: j['at'] as int,
        read: j['read'] as bool,
      );
}

class Api {
  static const _timeout = Duration(seconds: 30);

  static Future<String?> _token() async => (await SharedPreferences.getInstance()).getString('token');

  static Future<void> _setToken(String? t) async {
    final p = await SharedPreferences.getInstance();
    if (t == null) {
      await p.remove('token');
    } else {
      await p.setString('token', t);
    }
  }

  static Uri _uri(String path, [Map<String, String>? q]) {
    if (kServerUrl.isEmpty) {
      throw ApiException('عنوان السيرفر غير مضبوط بعد');
    }
    final base = kServerUrl.endsWith('/') ? kServerUrl.substring(0, kServerUrl.length - 1) : kServerUrl;
    return Uri.parse('$base$path').replace(queryParameters: q);
  }

  static Future<dynamic> _req(
    String method,
    String path, {
    Map<String, String>? q,
    Map<String, dynamic>? body,
    bool auth = true,
    Duration timeout = _timeout,
  }) async {
    final headers = <String, String>{'Content-Type': 'application/json; charset=utf-8'};
    if (auth) {
      final t = await _token();
      if (t != null) headers['Authorization'] = 'Bearer $t';
    }
    final uri = _uri(path, q);
    final encoded = body == null ? null : jsonEncode(body);
    late http.Response res;
    try {
      final f = switch (method) {
        'POST' => http.post(uri, headers: headers, body: encoded),
        'PUT' => http.put(uri, headers: headers, body: encoded),
        'DELETE' => http.delete(uri, headers: headers),
        _ => http.get(uri, headers: headers),
      };
      res = await f.timeout(timeout);
    } catch (_) {
      throw ApiException('تعذّر الاتصال بالسيرفر. تأكد من الإنترنت');
    }
    dynamic data;
    try {
      data = res.bodyBytes.isEmpty ? <String, dynamic>{} : jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      data = <String, dynamic>{};
    }
    if (res.statusCode >= 400) {
      final msg = (data is Map && data['error'] is String) ? data['error'] as String : 'خطأ (${res.statusCode})';
      throw ApiException(msg, status: res.statusCode);
    }
    return data;
  }

  // Auth

  static Future<User> register({
    required String name,
    required String username,
    required String email,
    required String password,
    String? avatarB64,
  }) async {
    final d = await _req('POST', '/api/register', auth: false, body: {
      'name': name,
      'username': username,
      'email': email,
      'password': password,
      'avatarB64': avatarB64,
    }) as Map<String, dynamic>;
    await _setToken(d['token'] as String);
    return User.fromJson(d['user'] as Map<String, dynamic>);
  }

  static Future<User> login(String id, String password) async {
    final d = await _req('POST', '/api/login', auth: false, body: {'id': id, 'password': password}) as Map<String, dynamic>;
    await _setToken(d['token'] as String);
    return User.fromJson(d['user'] as Map<String, dynamic>);
  }

  /// Returns the logged-in user, or null when there is no valid session.
  static Future<User?> me() async {
    if (await _token() == null) return null;
    try {
      return User.fromJson(await _req('GET', '/api/me') as Map<String, dynamic>);
    } on ApiException catch (e) {
      if (e.status == 401) await _setToken(null);
      return null;
    }
  }

  static Future<User> updateMe({String? name, String? avatarB64}) async {
    final body = <String, dynamic>{};
    if (name != null) body['name'] = name;
    if (avatarB64 != null) body['avatarB64'] = avatarB64;
    return User.fromJson(await _req('PUT', '/api/me', body: body) as Map<String, dynamic>);
  }

  static Future<void> logout() async {
    try {
      await _req('POST', '/api/logout');
    } catch (_) {}
    await _setToken(null);
  }

  // Items

  static Future<List<Item>> items(String edition, String cat) async {
    final list = await _req('GET', '/api/items', q: {'edition': edition, 'cat': cat}) as List;
    return list.map((e) => Item.fromJson(e as Map<String, dynamic>)).toList();
  }

  static Future<void> uploadItem({
    required String edition,
    required String cat,
    required String name,
    required Uint8List bytes,
    String? loader,
  }) async {
    await _req('POST', '/api/items',
        timeout: const Duration(minutes: 3),
        body: {
          'edition': edition,
          'cat': cat,
          'name': name,
          'loader': loader,
          'dataB64': base64Encode(bytes),
        });
  }

  static Future<void> deleteItem(String id) async {
    await _req('DELETE', '/api/items/$id');
  }

  static Future<Uint8List> download(String id) async {
    final t = await _token();
    late http.Response res;
    try {
      res = await http
          .get(_uri('/api/items/$id/file'), headers: {'Authorization': 'Bearer ${t ?? ''}'})
          .timeout(const Duration(minutes: 3));
    } catch (_) {
      throw ApiException('تعذّر تحميل الملف. تأكد من الإنترنت');
    }
    if (res.statusCode != 200) throw ApiException('تعذّر تحميل الملف', status: res.statusCode);
    return res.bodyBytes;
  }

  // Notifications

  static Future<({List<Notice> items, int unread})> notifications() async {
    final d = await _req('GET', '/api/notifications') as Map<String, dynamic>;
    final list = (d['items'] as List).map((e) => Notice.fromJson(e as Map<String, dynamic>)).toList();
    return (items: list, unread: d['unread'] as int);
  }

  static Future<void> markNoticesRead() async => _req('POST', '/api/notifications/read');

  static Future<void> clearNotices() async => _req('DELETE', '/api/notifications');
}
