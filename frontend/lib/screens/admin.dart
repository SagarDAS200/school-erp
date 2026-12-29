import 'package:flutter/material.dart';

import '../api.dart';
import '../widgets.dart';
import 'admin_forms.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key, required this.api});
  final Api api;

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  int _tab = 0;
  String? _role;

  Api get api => widget.api;

  Future<void> _open(Widget dialog, VoidCallback reload) async {
    final saved = await showDialog<bool>(context: context, builder: (_) => dialog);
    if (saved == true) reload();
  }

  Future<void> _delete(String path, String name, VoidCallback reload) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete $name?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    if (await attempt(context, () => api.delete(path))) reload();
  }

  Widget _overview() => Loader(
        key: const ValueKey('overview'),
        load: () => api.get('/admin/stats'),
        builder: (context, data, _) => [
          for (final entry in (data as Map<String, dynamic>).entries)
            Card(
              child: ListTile(
                title: Text(entry.key.toUpperCase()),
                trailing: Text('${entry.value}', style: Theme.of(context).textTheme.headlineSmall),
              ),
            ),
        ],
      );

  Widget _users() => Loader(
        key: ValueKey('users-$_role'),
        load: () async => [
          await api.get(_role == null ? '/admin/users' : '/admin/users?role=$_role'),
          await api.get('/admin/classes'),
        ],
        builder: (context, data, reload) {
          final users = data[0] as List;
          final classes = data[1] as List;
          return [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final role in [null, 'teacher', 'student', 'admin'])
                  ChoiceChip(
                    label: Text(role ?? 'all'),
                    selected: _role == role,
                    onSelected: (_) => setState(() => _role = role),
                  ),
                FilledButton.icon(
                  onPressed: () => _open(UserDialog(api: api, classes: classes), reload),
                  icon: const Icon(Icons.add),
                  label: const Text('Add user'),
                ),
              ],
            ),
            if (users.isEmpty) const ListTile(title: Text('No users')),
            for (final u in users)
              Card(
                child: ListTile(
                  title: Text('${u['name']}${u['is_active'] == true ? '' : ' (inactive)'}'),
                  subtitle: Text('${u['email']} · ${u['role']}'),
                  onTap: () => _open(
                    UserDialog(api: api, classes: classes, user: u as Map<String, dynamic>),
                    reload,
                  ),
                  trailing: u['id'] == api.user?['id']
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.delete_outline),
                          tooltip: 'Delete',
                          onPressed: () => _delete('/admin/users/${u['id']}', '${u['name']}', reload),
                        ),
                ),
              ),
          ];
        },
      );

  Widget _classes() => Loader(
        key: const ValueKey('classes'),
        load: () async => [await api.get('/admin/classes'), await api.get('/admin/users?role=teacher')],
        builder: (context, data, reload) {
          final classes = data[0] as List;
          final teachers = data[1] as List;
          return [
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: () => _open(ClassDialog(api: api, teachers: teachers), reload),
                icon: const Icon(Icons.add),
                label: const Text('Add class'),
              ),
            ),
            if (classes.isEmpty) const ListTile(title: Text('No classes')),
            for (final c in classes)
              Card(
                child: ListTile(
                  title: Text('${c['name']}'),
                  subtitle: Text('${c['teacher_name'] ?? 'No teacher'} · ${c['student_count']} students'),
                  onTap: () => _open(
                    ClassDialog(api: api, teachers: teachers, schoolClass: c as Map<String, dynamic>),
                    reload,
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: 'Delete',
                    onPressed: () => _delete('/admin/classes/${c['id']}', '${c['name']}', reload),
                  ),
                ),
              ),
          ];
        },
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Dashboard'),
        actions: [IconButton(onPressed: api.logout, icon: const Icon(Icons.logout), tooltip: 'Log out')],
      ),
      body: switch (_tab) { 0 => _overview(), 1 => _users(), _ => _classes() },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard), label: 'Overview'),
          NavigationDestination(icon: Icon(Icons.people), label: 'Users'),
          NavigationDestination(icon: Icon(Icons.class_), label: 'Classes'),
        ],
      ),
    );
  }
}
