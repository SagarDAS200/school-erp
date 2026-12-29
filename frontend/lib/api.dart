import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const apiUrl = String.fromEnvironment('API_URL', defaultValue: 'http://localhost:8000');

class ApiException implements Exception {
  ApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Holds the logged-in session and performs all HTTP calls.
class Api extends ChangeNotifier {
  String? _token;
  Map<String, dynamic>? user;

  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('token');
    if (_token == null) return;
    try {
      user = await get('/auth/me') as Map<String, dynamic>;
    } on ApiException {
      _token = null;
    }
  }

  Future<void> login(String email, String password) async {
    final data = await _send('POST', '/auth/login', {'email': email, 'password': password});
    _token = data['access_token'] as String;
    user = data['user'] as Map<String, dynamic>;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('token', _token!);
    notifyListeners();
  }

  Future<void> logout() async {
    _token = null;
    user = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('token');
    notifyListeners();
  }

  Future<dynamic> get(String path) => _send('GET', path);
  Future<dynamic> post(String path, Object body) => _send('POST', path, body);
  Future<dynamic> put(String path, Object body) => _send('PUT', path, body);
  Future<dynamic> patch(String path, Object body) => _send('PATCH', path, body);
  Future<dynamic> delete(String path) => _send('DELETE', path);

  Future<dynamic> _send(String method, String path, [Object? body]) async {
    final request = http.Request(method, Uri.parse('$apiUrl$path'));
    if (_token != null) request.headers['Authorization'] = 'Bearer $_token';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    final http.Response response;
    try {
      // Generous timeout: free hosting can take a minute to wake up.
      response = await http.Response.fromStream(
        await request.send().timeout(const Duration(seconds: 90)),
      );
    } on TimeoutException {
      throw ApiException('The server took too long to respond. Please retry.');
    } on http.ClientException {
      throw ApiException('Cannot reach the server. Check your connection.');
    }

    dynamic data;
    try {
      data = response.body.isEmpty ? null : jsonDecode(response.body);
    } on FormatException {
      throw ApiException('Unexpected server response (${response.statusCode}).');
    }
    if (response.statusCode < 300) return data;

    if (response.statusCode == 401 && user != null) await logout();
    final detail = data is Map ? data['detail'] : null;
    if (detail is String) throw ApiException(detail);
    if (detail is List && detail.isNotEmpty) {
      throw ApiException('${detail.first['loc'].last}: ${detail.first['msg']}');
    }
    throw ApiException('Request failed (${response.statusCode}).');
  }
}
