import 'package:flutter/material.dart';

import '../api.dart';
import '../widgets.dart';

class StudentScreen extends StatelessWidget {
  const StudentScreen({super.key, required this.api});
  final Api api;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Student Dashboard'),
        actions: [IconButton(onPressed: api.logout, icon: const Icon(Icons.logout), tooltip: 'Log out')],
      ),
      body: Loader(
        load: () => api.get('/student/dashboard'),
        builder: (context, data, _) => [
          Card(
            child: ListTile(
              leading: const Icon(Icons.person),
              title: Text('${data['name']}'),
              subtitle: Text(
                '${data['email']}\n'
                'Class: ${data['class_name'] ?? 'Not assigned'}\n'
                'Class teacher: ${data['teacher_name'] ?? 'Not assigned'}',
              ),
            ),
          ),
          ...recordWidgets(context, data as Map<String, dynamic>),
        ],
      ),
    );
  }
}
