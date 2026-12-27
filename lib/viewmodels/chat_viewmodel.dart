import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/chat_message.dart';
import '../providers/chat_providers.dart';

final chatProvider = AsyncNotifierProvider.autoDispose
    .family<ChatViewModel, List<ChatMessage>, String>(ChatViewModel.new);

class ChatViewModel extends AsyncNotifier<List<ChatMessage>> {
  ChatViewModel(this.conversationId);

  final String conversationId;
  String? _unsavedAnswer;

  @override
  Future<List<ChatMessage>> build() =>
      ref.watch(chatRepositoryProvider).loadMessages(conversationId);

  Future<void> send(String question) async {
    final messages = state.asData!.value;
    final repository = ref.read(chatRepositoryProvider);
    final saved = await repository.addMessage(
      conversationId: conversationId,
      role: 'user',
      content: question,
    );
    if (!ref.mounted) return;
    state = AsyncData([...messages, saved]);
    await reply();
  }

  Future<void> reply() async {
    final messages = state.asData!.value;
    if (messages.isEmpty || messages.last.role != 'user') return;
    final repository = ref.read(chatRepositoryProvider);
    final history = messages.length > 30
        ? messages.sublist(messages.length - 30)
        : messages;
    final answer =
        _unsavedAnswer ??
        await ref.read(apiServiceProvider).generateAnswer(history);
    _unsavedAnswer = answer;
    final saved = await repository.addMessage(
      conversationId: conversationId,
      role: 'assistant',
      content: answer,
    );
    _unsavedAnswer = null;
    if (ref.mounted) state = AsyncData([...messages, saved]);
  }
}
