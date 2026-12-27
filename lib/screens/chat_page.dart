import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/conversation.dart';
import '../providers/chat_providers.dart';
import '../services/api_service.dart';
import '../viewmodels/chat_viewmodel.dart';

class ConversationsPage extends ConsumerStatefulWidget {
  const ConversationsPage({super.key});

  @override
  ConsumerState<ConversationsPage> createState() => _ConversationsPageState();
}

class _ConversationsPageState extends ConsumerState<ConversationsPage> {
  bool _changing = false;

  Future<void> _create() async {
    setState(() => _changing = true);
    var title = '';
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Nouvelle conversation'),
          content: TextField(
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Titre'),
            maxLength: 100,
            onChanged: (value) => title = value.trim(),
            onSubmitted: (_) => Navigator.pop(context, true),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Créer'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
      final conversation = await ref
          .read(chatRepositoryProvider)
          .createConversation(title.isEmpty ? 'Nouvelle conversation' : title);
      if (!mounted) return;
      ref.invalidate(conversationsProvider);
      await _open(conversation);
    } catch (_) {
      if (mounted) _showError('Impossible de créer la conversation.');
    } finally {
      if (mounted) setState(() => _changing = false);
    }
  }

  Future<void> _delete(Conversation conversation) async {
    setState(() => _changing = true);
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Supprimer la conversation ?'),
          content: Text(conversation.title),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Supprimer'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
      await ref
          .read(chatRepositoryProvider)
          .deleteConversation(conversation.id);
      if (mounted) ref.invalidate(conversationsProvider);
    } catch (_) {
      if (mounted) _showError('Impossible de supprimer la conversation.');
    } finally {
      if (mounted) setState(() => _changing = false);
    }
  }

  Future<void> _open(Conversation conversation) => Navigator.of(context)
      .push<void>(
        MaterialPageRoute(builder: (_) => ChatPage(conversation: conversation)),
      );

  void _showError(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final conversations = ref.watch(conversationsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Assistant IA')),
      body: conversations.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(conversationsProvider),
            child: const Text('Chargement impossible. Réessayer'),
          ),
        ),
        data: (items) => items.isEmpty
            ? const Center(child: Text('Aucune conversation'))
            : ListView.builder(
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  return ListTile(
                    leading: const Icon(Icons.chat_bubble_outline),
                    title: Text(item.title),
                    onTap: _changing ? null : () => _open(item),
                    trailing: IconButton(
                      tooltip: 'Supprimer',
                      onPressed: _changing ? null : () => _delete(item),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  );
                },
              ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _changing ? null : _create,
        icon: const Icon(Icons.add),
        label: const Text('Nouvelle conversation'),
      ),
    );
  }
}

class ChatPage extends ConsumerStatefulWidget {
  const ChatPage({super.key, required this.conversation});

  final Conversation conversation;

  @override
  ConsumerState<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends ConsumerState<ChatPage> {
  final _input = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _submit({bool retry = false}) async {
    final question = _input.text.trim();
    if (_sending || (!retry && question.isEmpty)) return;
    final provider = chatProvider(widget.conversation.id);
    final viewModel = ref.read(provider.notifier);
    final initialCount = ref.read(provider).asData!.value.length;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      if (retry) {
        await viewModel.reply();
      } else {
        await viewModel.send(question);
      }
    } on ApiException catch (error) {
      if (mounted) _error = error.message;
    } on TimeoutException {
      if (mounted) _error = 'Le serveur met trop de temps à répondre.';
    } catch (_) {
      if (mounted) {
        _error = 'Envoi impossible. Vérifie FastAPI, Ollama et la connexion.';
      }
    } finally {
      if (mounted) {
        final count = ref.read(provider).asData?.value.length ?? initialCount;
        if (!retry && count > initialCount) _input.clear();
        setState(() => _sending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = chatProvider(widget.conversation.id);
    final state = ref.watch(provider);
    final messages = state.asData?.value;
    final canRetry =
        messages != null && messages.isNotEmpty && messages.last.role == 'user';
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(widget.conversation.title)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: state.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => Center(
                  child: TextButton(
                    onPressed: () => ref.invalidate(provider),
                    child: const Text('Chargement impossible. Réessayer'),
                  ),
                ),
                data: (items) => items.isEmpty
                    ? const Center(child: Text('Pose ta première question.'))
                    : ListView.builder(
                        reverse: true,
                        padding: const EdgeInsets.all(16),
                        itemCount: items.length,
                        itemBuilder: (context, index) {
                          final message = items[items.length - 1 - index];
                          final fromUser = message.role == 'user';
                          return Align(
                            alignment: fromUser
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: Container(
                              constraints: const BoxConstraints(maxWidth: 520),
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: fromUser
                                    ? colors.primaryContainer
                                    : colors.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: SelectableText(message.content),
                            ),
                          );
                        },
                      ),
              ),
            ),
            if (_sending) const LinearProgressIndicator(),
            if (_error case final error?)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(error, style: TextStyle(color: colors.error)),
              ),
            if (canRetry && !_sending)
              TextButton(
                onPressed: () => _submit(retry: true),
                child: const Text('Générer la réponse'),
              ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      enabled: messages != null && !_sending,
                      textInputAction: TextInputAction.send,
                      maxLength: 8000,
                      onSubmitted: (_) => _submit(),
                      decoration: const InputDecoration(
                        labelText: 'Ta question',
                        counterText: '',
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Envoyer',
                    onPressed: messages == null || _sending
                        ? null
                        : () => _submit(),
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
