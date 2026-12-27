import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class TasksPage extends StatefulWidget {
  const TasksPage({super.key});

  @override
  State<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends State<TasksPage> {
  final _uid = Supabase.instance.client.auth.currentUser?.id;
  final _pending = <int>{};
  bool _adding = false;

  late final _tasks = Supabase.instance.client.from('tasks');
  late final _taskSnapshots = _tasks
      .stream(primaryKey: ['id'])
      .eq('user_id', _uid!)
      .order('created_at', ascending: false);

  Future<void> _saveTask([
    int? taskId,
    String title = '',
    String description = '',
  ]) async {
    final uid = _uid;
    if (uid == null) return;

    final fields = await showDialog<({String title, String description})>(
      context: context,
      builder: (context) => _TaskForm(
        editing: taskId != null,
        title: title,
        description: description,
      ),
    );
    if (!mounted || fields == null) return;

    final data = {'title': fields.title, 'description': fields.description};
    if (taskId == null) {
      setState(() => _adding = true);
      try {
        await _tasks.insert({...data, 'completed': false, 'user_id': uid});
      } catch (error) {
        _showError(error, 'Impossible d’ajouter la tâche.');
      } finally {
        if (mounted) setState(() => _adding = false);
      }
    } else {
      await _writeTask(
        taskId,
        () => _tasks.update(data).eq('id', taskId).eq('user_id', uid),
      );
    }
  }

  Future<void> _deleteTask(int taskId, String title) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer la tâche ?'),
        content: Text(title),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await _writeTask(
      taskId,
      () => _tasks.delete().eq('id', taskId).eq('user_id', _uid!),
    );
  }

  Future<void> _writeTask(int taskId, Future<void> Function() write) async {
    if (_pending.contains(taskId)) return;
    setState(() => _pending.add(taskId));
    try {
      await write();
    } catch (error) {
      _showError(error, 'Impossible d’enregistrer le changement.');
    } finally {
      if (mounted) setState(() => _pending.remove(taskId));
    }
  }

  void _showError(Object error, String fallback) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(_errorMessage(error, fallback))));
  }

  String _errorMessage(Object? error, String fallback) {
    if (error is PostgrestException && error.code == '42501') {
      return 'Accès aux tâches refusé par Supabase.';
    }
    return fallback;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mes tâches')),
      floatingActionButton: _uid == null
          ? null
          : FloatingActionButton(
              tooltip: 'Ajouter une tâche',
              onPressed: _adding ? null : () => _saveTask(),
              child: _adding
                  ? const SizedBox.square(
                      dimension: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.add),
            ),
      body: _uid == null
          ? const Center(child: Text('Connectez-vous pour voir vos tâches.'))
          : StreamBuilder<List<Map<String, dynamic>>>(
              stream: _taskSnapshots,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      _errorMessage(
                        snapshot.error,
                        'Impossible de charger les tâches.',
                      ),
                    ),
                  );
                }

                final documents = snapshot.data;
                if (documents == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (documents.isEmpty) {
                  return const Center(
                    child: Text('Aucune tâche pour le moment.'),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.only(bottom: 80),
                  itemCount: documents.length,
                  itemBuilder: (context, index) {
                    final data = documents[index];
                    final taskId = data['id'] as int;
                    final title = data['title']?.toString() ?? 'Sans titre';
                    final description = data['description']?.toString() ?? '';
                    final completed = data['completed'] == true;
                    final pending = _pending.contains(taskId);
                    return ListTile(
                      key: ValueKey(taskId),
                      leading: Checkbox(
                        value: completed,
                        onChanged: pending
                            ? null
                            : (value) => _writeTask(
                                taskId,
                                () => _tasks
                                    .update({'completed': value ?? false})
                                    .eq('id', taskId)
                                    .eq('user_id', _uid),
                              ),
                        semanticLabel: 'Tâche terminée : $title',
                      ),
                      title: Text(title),
                      subtitle: description.isEmpty ? null : Text(description),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Modifier',
                            onPressed: pending
                                ? null
                                : () => _saveTask(taskId, title, description),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                          IconButton(
                            tooltip: 'Supprimer',
                            onPressed: pending
                                ? null
                                : () => _deleteTask(taskId, title),
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}

class _TaskForm extends StatefulWidget {
  const _TaskForm({
    required this.editing,
    required this.title,
    required this.description,
  });

  final bool editing;
  final String title;
  final String description;

  @override
  State<_TaskForm> createState() => _TaskFormState();
}

class _TaskFormState extends State<_TaskForm> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.title);
  late final _description = TextEditingController(text: widget.description);

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.editing ? 'Modifier la tâche' : 'Nouvelle tâche'),
      scrollable: true,
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _title,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Titre'),
              validator: (value) =>
                  (value ?? '').trim().isEmpty ? 'Titre obligatoire' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _description,
              decoration: const InputDecoration(labelText: 'Description'),
              maxLines: 3,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.of(context).pop((
              title: _title.text.trim(),
              description: _description.text.trim(),
            ));
          },
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}
