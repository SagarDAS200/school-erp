import 'package:flutter/material.dart';

import '../api.dart';
import '../widgets.dart';

class TeacherScreen extends StatelessWidget {
  const TeacherScreen({super.key, required this.api});
  final Api api;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Teacher Dashboard'),
        actions: [IconButton(onPressed: api.logout, icon: const Icon(Icons.logout), tooltip: 'Log out')],
      ),
      body: Loader(
        load: () => api.get('/teacher/classes'),
        builder: (context, data, _) => [
          Text('Welcome, ${api.user?['name']}', style: Theme.of(context).textTheme.titleLarge),
          if ((data as List).isEmpty) const ListTile(title: Text('No classes assigned yet')),
          for (final c in data) ...[
            const SizedBox(height: 16),
            Text('${c['name']} (${(c['students'] as List).length} students)'),
            for (final s in c['students'] as List)
              Card(
                child: ListTile(
                  title: Text('${s['name']}'),
                  subtitle: Text('${s['email']}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => StudentRecord(api: api, id: s['id'] as int)),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class StudentRecord extends StatelessWidget {
  const StudentRecord({super.key, required this.api, required this.id});
  final Api api;
  final int id;

  Future<void> _addMark(BuildContext context, VoidCallback reload) async {
    final saved = await showDialog<bool>(context: context, builder: (_) => _MarkDialog(api: api, id: id));
    if (saved == true) reload();
  }

  Future<void> _attendance(BuildContext context, bool present, VoidCallback reload) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 1),
      lastDate: now,
      helpText: present ? 'Mark present on' : 'Mark absent on',
    );
    if (date == null || !context.mounted) return;
    final ok = await attempt(
      context,
      () => api.put('/teacher/students/$id/attendance', {
        'date': date.toIso8601String().substring(0, 10),
        'present': present,
      }),
    );
    if (ok) reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Student Record')),
      body: Loader(
        load: () => api.get('/teacher/students/$id'),
        builder: (context, data, reload) => [
          Text('${data['name']}', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(onPressed: () => _addMark(context, reload), child: const Text('Add / update mark')),
              OutlinedButton(onPressed: () => _attendance(context, true, reload), child: const Text('Present')),
              OutlinedButton(onPressed: () => _attendance(context, false, reload), child: const Text('Absent')),
            ],
          ),
          ...recordWidgets(context, data as Map<String, dynamic>),
        ],
      ),
    );
  }
}

class _MarkDialog extends StatefulWidget {
  const _MarkDialog({required this.api, required this.id});
  final Api api;
  final int id;

  @override
  State<_MarkDialog> createState() => _MarkDialogState();
}

class _MarkDialogState extends State<_MarkDialog> {
  final _form = GlobalKey<FormState>();
  final _subject = TextEditingController();
  final _score = TextEditingController();

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final ok = await attempt(
      context,
      () => widget.api.put('/teacher/students/${widget.id}/marks', {
        'subject': _subject.text.trim(),
        'score': int.parse(_score.text),
      }),
    );
    if (ok && mounted) Navigator.pop(context, true);
  }

  @override
  void dispose() {
    _subject.dispose();
    _score.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Mark'),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _subject,
              maxLength: 50,
              decoration: const InputDecoration(labelText: 'Subject'),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Required' : null,
            ),
            TextFormField(
              controller: _score,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Score (0-100)'),
              validator: (v) {
                final n = int.tryParse(v ?? '');
                return n != null && n >= 0 && n <= 100 ? null : 'Enter 0 to 100';
              },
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
