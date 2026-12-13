import 'package:flutter/material.dart';

import '../app_controller.dart';
import '../core/models.dart';

class SourceScreen extends StatelessWidget {
  const SourceScreen({super.key, required this.controller});
  final AppController controller;
  Future<void> _credentials(BuildContext context, SourceConfig source) async {
    final user = TextEditingController(text: source.username),
        pass = TextEditingController();
    var kind = source.authKind == 'none' ? 'digest' : source.authKind;
    final save = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Credentials'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: kind,
                items: const [
                  DropdownMenuItem(value: 'digest', child: Text('HTTP Digest')),
                  DropdownMenuItem(value: 'basic', child: Text('HTTP Basic')),
                  DropdownMenuItem(
                    value: 'form-csrf',
                    child: Text('Calibre-Web login'),
                  ),
                ],
                onChanged: (v) => setState(() => kind = v!),
              ),
              TextField(
                controller: user,
                decoration: const InputDecoration(labelText: 'Username'),
              ),
              TextField(
                controller: pass,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Password'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (save == true)
      await controller.credentials(source, user.text, pass.text, kind);
  }

  Future<void> _add(BuildContext context) async {
    final field = TextEditingController();
    final url = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add library'),
        content: TextField(
          controller: field,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'URL'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, field.text),
            child: const Text('Detect'),
          ),
        ],
      ),
    );
    if (url == null || url.trim().isEmpty || !context.mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    try {
      final fp = await controller.detect(url);
      if (context.mounted) Navigator.pop(context);
      if (!context.mounted) return;
      final yes = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Detection result'),
          content: Text(
            'Platform: ${fp.platform.name}\n${fp.observation ?? ''}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: fp.platform.name == 'unknown'
                  ? null
                  : () => Navigator.pop(ctx, true),
              child: const Text('Add'),
            ),
          ],
        ),
      );
      if (yes == true) await controller.add(url, fp);
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: controller,
        builder: (_, __) => Scaffold(
          appBar: AppBar(
            title: Text('Sources (${controller.sources.length})'),
            actions: [
              IconButton(
                tooltip: 'Reset seeds',
                onPressed: controller.reset,
                icon: const Icon(Icons.restore),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _add(context),
            icon: const Icon(Icons.add),
            label: const Text('Add source'),
          ),
          body: ListView.builder(
            itemCount: controller.sources.length,
            itemBuilder: (_, i) {
              final s = controller.sources[i];
              final health = controller.statuses[s.id];
              return ListTile(
                leading: Icon(
                  health == null
                      ? Icons.cloud_outlined
                      : health.name == 'ok'
                          ? Icons.check_circle
                          : Icons.error_outline,
                ),
                title: Text(s.displayName),
                subtitle: Text('${s.platformHint} · ${s.url}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Credentials',
                      icon: const Icon(Icons.key_outlined),
                      onPressed: () => _credentials(context, s),
                    ),
                    Switch(
                      value: s.enabled,
                      onChanged: (v) => controller.toggle(s, v),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => controller.remove(s),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );
}
