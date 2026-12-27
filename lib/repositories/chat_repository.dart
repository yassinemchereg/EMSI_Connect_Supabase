import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/chat_message.dart';
import '../models/conversation.dart';

class ChatRepository {
  const ChatRepository(this.client);

  final SupabaseClient client;

  Future<List<Conversation>> loadConversations() async {
    final rows = await client
        .from('conversations')
        .select()
        .order('created_at', ascending: false);
    return rows.map(Conversation.fromJson).toList();
  }

  Future<Conversation> createConversation(String title) async {
    final user = client.auth.currentUser;
    if (user == null) {
      throw StateError('Connexion requise.');
    }
    final row = await client
        .from('conversations')
        .insert({'user_id': user.id, 'title': title.trim()})
        .select()
        .single();
    return Conversation.fromJson(row);
  }

  Future<List<ChatMessage>> loadMessages(String conversationId) async {
    final rows = await client
        .from('messages')
        .select()
        .eq('conversation_id', conversationId)
        .order('created_at', ascending: true)
        .order('id', ascending: true);
    return rows.map(ChatMessage.fromJson).toList();
  }

  Future<ChatMessage> addMessage({
    required String conversationId,
    required String role,
    required String content,
  }) async {
    final row = await client
        .from('messages')
        .insert({
          'conversation_id': conversationId,
          'role': role,
          'content': content,
        })
        .select()
        .single();
    return ChatMessage.fromJson(row);
  }

  Future<void> deleteConversation(String id) async {
    await client.from('conversations').delete().eq('id', id);
  }
}
