import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../api.dart';
import '../data.dart';

class ItemsScreen extends StatefulWidget {
  final User user;
  final Edition edition;
  final Cat cat;
  const ItemsScreen({super.key, required this.user, required this.edition, required this.cat});

  @override
  State<ItemsScreen> createState() => _ItemsScreenState();
}

class _ItemsScreenState extends State<ItemsScreen> {
  List<Item> _all = [];
  String _query = '';
  String? _loader; // null = all
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await Api.items(widget.edition.key, widget.cat.key);
      if (mounted) setState(() => _all = list);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  /// Shows a progress dialog while [task] runs.
  Future<T> _withProgress<T>(Future<T> Function() task) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(color: kGreen),
            SizedBox(width: 16),
            Expanded(child: Text('جاري التنفيذ...')),
          ],
        ),
      ),
    );
    try {
      return await task();
    } finally {
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
    }
  }

  Future<String?> _pickLoader() {
    return showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: const Text('اختر اللودر'),
        children: [
          for (final l in kLoaders)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(c, l.$1),
              child: Text(l.$2, style: const TextStyle(fontSize: 16)),
            ),
        ],
      ),
    );
  }

  Future<void> _upload() async {
    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: widget.cat.exts,
        withData: true,
      );
      final f = res?.files.single;
      final bytes = f?.bytes;
      if (f == null || bytes == null) return;

      String? loader;
      if (widget.cat.loaders) {
        loader = await _pickLoader();
        if (loader == null) return;
      }

      await _withProgress(() => Api.uploadItem(
            edition: widget.edition.key,
            cat: widget.cat.key,
            name: f.name,
            bytes: bytes,
            loader: loader,
          ));
      _snack('تم رفع ${f.name}');
      _reload();
    } on ApiException catch (e) {
      _snack(e.message);
    } catch (e) {
      _snack('تعذّر رفع الملف: $e');
    }
  }

  Future<void> _download(Item it) async {
    try {
      final bytes = await _withProgress(() => Api.download(it.id));
      final path = await FilePicker.platform.saveFile(fileName: it.name, bytes: bytes);
      if (path != null) _snack('تم حفظ الملف');
    } on ApiException catch (e) {
      _snack(e.message);
    } catch (e) {
      _snack('تعذّر حفظ الملف: $e');
    }
  }

  Future<void> _delete(Item it) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('حذف الملف؟'),
        content: Text(it.name),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('حذف')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await Api.deleteItem(it.id);
      _reload();
    } on ApiException catch (e) {
      _snack(e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.toLowerCase();
    final shown = _all
        .where((i) => i.name.toLowerCase().contains(q))
        .where((i) => _loader == null || i.loader == _loader)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.cat.title} · ${widget.edition.title}'),
        actions: [IconButton(tooltip: 'تحديث', icon: const Icon(Icons.refresh), onPressed: _reload)],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                onPressed: _upload,
                icon: const Icon(Icons.add),
                label: const Text('رفع ملف جديد', style: TextStyle(fontSize: 16)),
              ),
            ),
          ),
          if (widget.cat.loaders)
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final l in <(String?, String)>[(null, 'الكل'), ...kLoaders])
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: ChoiceChip(
                        label: Text(l.$2),
                        selected: _loader == l.$1,
                        selectedColor: kLightGreen.withOpacity(.35),
                        onSelected: (_) => setState(() => _loader = l.$1),
                      ),
                    ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'ابحث في ${widget.cat.title}...',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
          Expanded(child: _body(shown)),
        ],
      ),
    );
  }

  Widget _body(List<Item> shown) {
    if (_loading) return const Center(child: CircularProgressIndicator(color: kGreen));
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: _reload, child: const Text('إعادة المحاولة')),
          ],
        ),
      );
    }
    if (shown.isEmpty) {
      return Center(
        child: Text(_all.isEmpty ? 'لا توجد ملفات بعد. اضغط "رفع ملف جديد".' : 'لا توجد نتائج'),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      itemCount: shown.length,
      itemBuilder: (_, i) {
        final it = shown[i];
        final mine = it.uploader == widget.user.username;
        final sizeMb = (it.size / 1024 / 1024).toStringAsFixed(2);
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: kLightGreen.withOpacity(.2),
              child: Icon(widget.cat.icon, color: kGreen),
            ),
            title: Text(it.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text('$sizeMb MB${it.loader != null ? ' · ${it.loader}' : ''}'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'تحميل',
                  icon: const Icon(Icons.download, color: kGreen),
                  onPressed: () => _download(it),
                ),
                if (mine)
                  IconButton(
                    tooltip: 'حذف',
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    onPressed: () => _delete(it),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
