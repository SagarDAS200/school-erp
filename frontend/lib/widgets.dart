import 'package:flutter/material.dart';

import 'api.dart';

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

/// Runs an action and shows any API error. Returns true on success.
Future<bool> attempt(BuildContext context, Future<dynamic> Function() action) async {
  try {
    await action();
    return true;
  } on ApiException catch (e) {
    if (context.mounted) showMessage(context, e.message);
    return false;
  }
}

/// Loads data with spinner, error + retry and pull-to-refresh.
class Loader extends StatefulWidget {
  const Loader({super.key, required this.load, required this.builder});
  final Future<dynamic> Function() load;
  final List<Widget> Function(BuildContext context, dynamic data, VoidCallback reload) builder;

  @override
  State<Loader> createState() => _LoaderState();
}

class _LoaderState extends State<Loader> {
  late Future<dynamic> _future = widget.load();

  void _reload() {
    if (!mounted) return;
    setState(() {
      _future = widget.load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<dynamic>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${snapshot.error}', textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton(onPressed: _reload, child: const Text('Retry')),
              ],
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: widget.builder(context, snapshot.data, _reload),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Marks and attendance, shared by the teacher and student views.
List<Widget> recordWidgets(BuildContext context, Map<String, dynamic> data) {
  final title = Theme.of(context).textTheme.titleMedium;
  final marks = data['marks'] as List;
  final days = data['attendance'] as List;
  final percent = data['attendance_percent'];
  return [
    const SizedBox(height: 16),
    Text('Marks', style: title),
    if (marks.isEmpty) const ListTile(title: Text('No marks yet')),
    for (final m in marks) ListTile(title: Text('${m['subject']}'), trailing: Text('${m['score']} / 100')),
    const SizedBox(height: 16),
    Text(percent == null ? 'Attendance' : 'Attendance: $percent%', style: title),
    if (days.isEmpty) const ListTile(title: Text('No attendance yet')),
    for (final d in days)
      ListTile(title: Text('${d['date']}'), trailing: Text(d['present'] == true ? 'Present' : 'Absent')),
  ];
}
