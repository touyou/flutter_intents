import 'package:app_intents/app_intents.dart';
import 'package:app_intents_annotations/app_intents_annotations.dart';

import '../models/task.dart';
import '../repositories/task_repository.dart';

part 'task_entity.intent.dart';

/// What the system calls the task entity type.
const taskEntityIdentifier = 'com.example.taskapp.TaskEntity';

/// Entity specification for tasks.
///
/// This allows tasks to be used as parameters in Siri intents
/// with proper display and search capabilities.
@EntitySpec(
  identifier: taskEntityIdentifier,
  title: 'Task',
  pluralTitle: 'Tasks',
  description: 'A task in your task list',
  persistedCacheKey: 'com.example.taskapp.cache.tasks',
)
class TaskEntitySpec extends EntitySpecBase<Task> {
  @EntityId()
  final String id;

  @EntityTitle()
  final String title;

  @EntitySubtitle()
  final String? description;

  @EntityImage()
  final String? iconName;

  TaskEntitySpec({
    required this.id,
    required this.title,
    this.description,
    this.iconName,
  });
}

/// Query handler for TaskEntity.
Future<List<Task>> taskEntityQuery(List<String> identifiers) async {
  return TaskRepository.instance.getTasksByIds(identifiers);
}

/// Suggested entities handler for TaskEntity.
/// Returns all incomplete tasks as suggestions.
Future<List<Task>> taskEntitySuggestedEntities() async {
  return TaskRepository.instance
      .getAllTasks()
      .where((t) => !t.isCompleted)
      .toList();
}
