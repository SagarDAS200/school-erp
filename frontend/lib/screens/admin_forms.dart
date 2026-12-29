import 'package:flutter/material.dart';

import '../api.dart';
import '../widgets.dart';

class UserDialog extends StatefulWidget {
  const UserDialog({super.key, required this.api, required this.classes, this.user});
  final Api api;
  final List<dynamic> classes;
  final Map<String, dynamic>? user; // null means "create"

  @override
  State<UserDialog> createState() => _UserDialogState();
}

class _UserDialogState extends State<UserDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.user?['name'] as String?);
  final _email = TextEditingController();
  final _password = TextEditingController();
  late String _role = widget.user?['role'] as String? ?? 'student';
  late int? _classId = widget.user?['class_id'] as int?;
  late bool _active = widget.user?['is_active'] as bool? ?? true;

  bool get _isNew => widget.user == null;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final body = <String, dynamic>{
      'name': _name.text.trim(),
      'class_id': _role == 'student' ? _classId : null,
      if (_password.text.isNotEmpty) 'password': _password.text,
      if (_isNew) 'email': _email.text.trim(),
      if (_isNew) 'role': _role,
      if (!_isNew) 'is_active': _active,
    };
    final ok = await attempt(
      context,
      () => _isNew
          ? widget.api.post('/admin/users', body)
          : widget.api.patch('/admin/users/${widget.user!['id']}', body),
    );
    if (ok && mounted) Navigator.pop(context, true);
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_isNew ? 'Add user' : 'Edit user'),
      content: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (v) => (v ?? '').trim().length < 2 ? 'At least 2 characters' : null,
              ),
              if (_isNew)
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email'),
                  validator: (v) => (v ?? '').contains('@') ? null : 'Enter a valid email',
                ),
              TextFormField(
                controller: _password,
                obscureText: true,
                decoration: InputDecoration(labelText: _isNew ? 'Password' : 'New password (optional)'),
                validator: (v) {
                  final value = v ?? '';
                  if (!_isNew && value.isEmpty) return null;
                  return value.length < 8 ? 'At least 8 characters' : null;
                },
              ),
              if (_isNew)
                DropdownButtonFormField<String>(
                  initialValue: _role,
                  decoration: const InputDecoration(labelText: 'Role'),
                  items: const [
                    DropdownMenuItem(value: 'student', child: Text('Student')),
                    DropdownMenuItem(value: 'teacher', child: Text('Teacher')),
                    DropdownMenuItem(value: 'admin', child: Text('Admin')),
                  ],
                  onChanged: (v) => setState(() => _role = v!),
                ),
              if (_role == 'student')
                DropdownButtonFormField<int?>(
                  initialValue: _classId,
                  decoration: const InputDecoration(labelText: 'Class'),
                  items: [
                    const DropdownMenuItem<int?>(value: null, child: Text('None')),
                    for (final c in widget.classes)
                      DropdownMenuItem<int?>(value: c['id'] as int, child: Text('${c['name']}')),
                  ],
                  onChanged: (v) => _classId = v,
                ),
              if (!_isNew && widget.user!['id'] != widget.api.user?['id'])
                SwitchListTile(
                  title: const Text('Active'),
                  value: _active,
                  onChanged: (v) => setState(() => _active = v),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}

class ClassDialog extends StatefulWidget {
  const ClassDialog({super.key, required this.api, required this.teachers, this.schoolClass});
  final Api api;
  final List<dynamic> teachers;
  final Map<String, dynamic>? schoolClass;

  @override
  State<ClassDialog> createState() => _ClassDialogState();
}

class _ClassDialogState extends State<ClassDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.schoolClass?['name'] as String?);
  late int? _teacherId = widget.schoolClass?['teacher_id'] as int?;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final body = {'name': _name.text.trim(), 'teacher_id': _teacherId};
    final ok = await attempt(
      context,
      () => widget.schoolClass == null
          ? widget.api.post('/admin/classes', body)
          : widget.api.put('/admin/classes/${widget.schoolClass!['id']}', body),
    );
    if (ok && mounted) Navigator.pop(context, true);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.schoolClass == null ? 'Add class' : 'Edit class'),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _name,
              maxLength: 50,
              decoration: const InputDecoration(labelText: 'Class name'),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null,
            ),
            DropdownButtonFormField<int?>(
              initialValue: _teacherId,
              decoration: const InputDecoration(labelText: 'Teacher'),
              items: [
                const DropdownMenuItem<int?>(value: null, child: Text('None')),
                for (final t in widget.teachers)
                  DropdownMenuItem<int?>(value: t['id'] as int, child: Text('${t['name']}')),
              ],
              onChanged: (v) => _teacherId = v,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
