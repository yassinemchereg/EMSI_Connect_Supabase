import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/chat_message.dart';

class ApiException implements Exception {
  const ApiException(this.message);

  final String message;
}

class ApiService {
  const ApiService();

  static const baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000',
  );

  Future<String> generateAnswer(List<ChatMessage> messages) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/chat'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'messages': messages.map((message) => message.toApiJson()).toList(),
          }),
        )
        .timeout(const Duration(seconds: 135));

    final body = jsonDecode(utf8.decode(response.bodyBytes));
    if (response.statusCode != 200) {
      final detail = body is Map ? body['detail'] : null;
      throw ApiException(detail is String ? detail : 'Erreur du serveur.');
    }

    final answer = body is Map ? body['answer'] : null;
    if (answer is! String || answer.trim().isEmpty) {
      throw const ApiException('Réponse vide ou invalide.');
    }
    return answer;
  }
}
