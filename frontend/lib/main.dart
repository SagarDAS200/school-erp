import 'package:flutter/material.dart';

import 'api.dart';
import 'screens/admin.dart';
import 'screens/login.dart';
import 'screens/student.dart';
import 'screens/teacher.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final api = Api();
  await api.restore();
  runApp(SchoolApp(api: api));
}

class SchoolApp extends StatelessWidget {
  const SchoolApp({super.key, required this.api});
  final Api api;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: api,
      builder: (context, _) => MaterialApp(
        // A new key per user drops any open dialogs or pages on logout.
        key: ValueKey(api.user?['id']),
        title: 'School ERP',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: Colors.indigo),
        home: switch (api.user?['role']) {
          'admin' => AdminScreen(api: api),
          'teacher' => TeacherScreen(api: api),
          'student' => StudentScreen(api: api),
          _ => LoginScreen(api: api),
        },
      ),
    );
  }
}
