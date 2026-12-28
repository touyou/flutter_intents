import 'package:app_intents_codegen/src/generator/kotlin_generator.dart';
import 'package:app_intents_codegen/src/models/entity_info.dart';
import 'package:app_intents_codegen/src/models/enum_info.dart';
import 'package:app_intents_codegen/src/models/intent_info.dart';
import 'package:test/test.dart';

void main() {
  group('KotlinGenerator', () {
    late KotlinGenerator generator;

    setUp(() {
      generator = KotlinGenerator();
    });

    group('dartTypeToKotlinType', () {
      test('maps String to String', () {
        expect(generator.dartTypeToKotlinType('String'), equals('String'));
      });

      test('maps int to Int', () {
        expect(generator.dartTypeToKotlinType('int'), equals('Int'));
      });

      test('maps double to Double', () {
        expect(generator.dartTypeToKotlinType('double'), equals('Double'));
      });

      test('maps bool to Boolean', () {
        expect(generator.dartTypeToKotlinType('bool'), equals('Boolean'));
      });

      test('maps DateTime to String (ISO8601)', () {
        expect(generator.dartTypeToKotlinType('DateTime'), equals('String'));
      });

      test('maps nullable types correctly', () {
        expect(generator.dartTypeToKotlinType('String?'), equals('String?'));
        expect(generator.dartTypeToKotlinType('int?'), equals('Int?'));
        expect(generator.dartTypeToKotlinType('DateTime?'), equals('String?'));
        expect(generator.dartTypeToKotlinType('bool?'), equals('Boolean?'));
      });

      test('returns original type for unknown types', () {
        expect(
          generator.dartTypeToKotlinType('CustomType'),
          equals('CustomType'),
        );
      });

      test('maps IntentFile to String', () {
        expect(generator.dartTypeToKotlinType('IntentFile'), equals('String'));
      });

      test('maps IntentFile? to String?', () {
        expect(
          generator.dartTypeToKotlinType('IntentFile?'),
          equals('String?'),
        );
      });
    });

    group('generateIntent', () {
      test('generates basic @AppFunctionDeclaration method', () {
        final intentInfo = IntentInfo(
          className: 'GreetIntent',
          identifier: 'com.example.greet',
          title: 'Greet User',
          implementation: IntentImplementationType.dart,
          parameters: [],
        );

        final result = generator.generateIntent(intentInfo);

        expect(
          result,
          contains('import androidx.appfunctions.AppFunctionDeclaration\n'),
        );
        expect(
          result,
          contains('@AppFunctionDeclaration(isDescribedByKDoc = true)'),
        );
        expect(result, contains('suspend fun greet(): String {'));
      });

      // appfunctions alpha10 moved @AppFunction out of appfunctions-service,
      // alpha12 made AppFunctionContext @RestrictTo(LIBRARY_GROUP) (the
      // release notes call it removed), and alpha13 renamed @AppFunction to
      // @AppFunctionDeclaration. Functions declared inside an
      // @AppFunctionServiceEntryPoint take no context parameter.
      test('does not emit the removed AppFunctionContext parameter', () {
        final intentInfo = IntentInfo(
          className: 'CreateTaskIntent',
          identifier: 'com.example.createTask',
          title: 'Create Task',
          implementation: IntentImplementationType.dart,
          parameters: [
            IntentParamInfo(
              fieldName: 'title',
              dartType: 'String',
              title: 'Task Title',
              isOptional: false,
            ),
          ],
        );

        final result = generator.generateIntent(intentInfo);

        expect(result, isNot(contains('AppFunctionContext')));
        expect(result, isNot(contains('appFunctionContext')));
        expect(result, isNot(contains('androidx.appfunctions.service')));
        expect(result, contains('suspend fun createTask(\n'));
        expect(result, contains('    title: String\n'));
      });

      test('generates KDoc with title when no description', () {
        final intentInfo = IntentInfo(
          className: 'GreetIntent',
          identifier: 'com.example.greet',
          title: 'Greet User',
          implementation: IntentImplementationType.dart,
          parameters: [],
        );

        final result = generator.generateIntent(intentInfo);

        expect(result, contains('/**'));
        expect(result, contains(' * Greet User'));
        expect(result, contains(' */'));
      });

      test('generates KDoc with description when provided', () {
        final intentInfo = IntentInfo(
          className: 'GreetIntent',
          identifier: 'com.example.greet',
          title: 'Greet User',
          description: 'Greets the user with a friendly message',
          implementation: IntentImplementationType.dart,
          parameters: [],
        );

        final result = generator.generateIntent(intentInfo);

        expect(result, contains(' * Greets the user with a friendly message'));
      });

      test('generates KDoc with multiline description', () {
        final intentInfo = IntentInfo(
          className: 'CreatePostIntent',
          identifier: 'com.example.createPost',
          title: 'Create a post',
          description:
              "Create posts in specific teams you're part of on Habee.\nIt will be available after you open the team list once.",
          implementation: IntentImplementationType.dart,
          parameters: [],
        );

        final result = generator.generateIntent(intentInfo);

        expect(
          result,
          contains(
            " * Create posts in specific teams you're part of on Habee.\n"
            " * It will be available after you open the team list once.",
          ),
        );
      });

      test('generates intent with String parameter', () {
        final intentInfo = IntentInfo(
          className: 'CreateTaskIntent',
          identifier: 'com.example.createTask',
          title: 'Create Task',
          implementation: IntentImplementationType.dart,
          parameters: [
            IntentParamInfo(
              fieldName: 'title',
              dartType: 'String',
              title: 'Task Title',
              isOptional: false,
            ),
          ],
        );

        final result = generator.generateIntent(intentInfo);

        expect(result, contains('title: String'));
        expect(result, contains('params["title"] = title'));
      });

      test('generates intent with optional parameter', () {
        final intentInfo = IntentInfo(
          className: 'CreateTaskIntent',
          identifier: 'com.example.createTask',
          title: 'Create Task',
          implementation: IntentImplementationType.dart,
          parameters: [
            IntentParamInfo(
              fieldName: 'dueDate',
              dartType: 'DateTime?',
              title: 'Due Date',
              isOptional: true,
            ),
          ],
        );

        final result = generator.generateIntent(intentInfo);

        expect(result, contains('dueDate: String? = null'));
        expect(
          result,
          contains('if (dueDate != null) params["dueDate"] = dueDate'),
        );
      });

      test('generates intent with parameter description in KDoc', () {
        final intentInfo = IntentInfo(
          className: 'CreateTaskIntent',
          identifier: 'com.example.createTask',
          title: 'Create Task',
          implementation: IntentImplementationType.dart,
          parameters: [
            IntentParamInfo(
              fieldName: 'title',
              dartType: 'String',
              title: 'Task Title',
              description: 'The title of the task to create',
              isOptional: false,
            ),
          ],
        );

        final result = generator.generateIntent(intentInfo);

        expect(
          result,
          contains('@param title The title of the task to create'),
        );
      });

      test('generates intent with multiple type mappings', () {
        final intentInfo = IntentInfo(
          className: 'TestIntent',
          identifier: 'com.example.test',
          title: 'Test Intent',
          implementation: IntentImplementationType.dart,
          parameters: [
            IntentParamInfo(
              fieldName: 'stringParam',
              dartType: 'String',
              title: 'String Param',
              isOptional: false,
            ),
            IntentParamInfo(
              fieldName: 'intParam',
              dartType: 'int',
              title: 'Int Param',
              isOptional: false,
            ),
            IntentParamInfo(
              fieldName: 'boolParam',
              dartType: 'bool',
              title: 'Bool Param',
              isOptional: false,
            ),
            IntentParamInfo(
              fieldName: 'doubleParam',
              dartType: 'double',
              title: 'Double Param',
              isOptional: false,
            ),
          ],
        );

        final result = generator.generateIntent(intentInfo);

        expect(result, contains('stringParam: String'));
        expect(result, contains('intParam: Int'));
        expect(result, contains('boolParam: Boolean'));
        expect(result, contains('doubleParam: Double'));
      });

      test('derives function name from identifier', () {
        final intentInfo = IntentInfo(
          className: 'CreateTaskIntent',
          identifier: 'com.example.taskapp.createTask',
          title: 'Create Task',
          implementation: IntentImplementationType.dart,
          parameters: [],
        );

        final result = generator.generateIntent(intentInfo);

        expect(result, contains('suspend fun createTask('));
      });

      test('delegates to bridge with correct identifier', () {
        final intentInfo = IntentInfo(
          className: 'CreateTaskIntent',
          identifier: 'com.example.taskapp.createTask',
          title: 'Create Task',
          implementation: IntentImplementationType.dart,
          parameters: [],
        );

        final result = generator.generateIntent(intentInfo);

        expect(
          result,
          contains(
            'bridge.executeIntent("com.example.taskapp.createTask", params)',
          ),
        );
      });

      test('exempts a longRunning intent from the per-call timeout', () {
        final intentInfo = IntentInfo(
          className: 'ExportTasksIntent',
          identifier: 'com.example.taskapp.exportTasks',
          title: 'Export Tasks',
          implementation: IntentImplementationType.dart,
          parameters: [],
          longRunning: true,
        );

        final result = generator.generateIntent(intentInfo);

        expect(
          result,
          contains(
            'bridge.executeIntent("com.example.taskapp.exportTasks", params, longRunning = true)',
          ),
        );
      });

      test('ignores iOS-specific urlScheme field', () {
        final intentInfo = IntentInfo(
          className: 'CreateTaskIntent',
          identifier: 'com.example.createTask',
          title: 'Create Task',
          implementation: IntentImplementationType.dart,
          parameters: [],
          urlScheme: 'taskapp',
          urlAction: 'create',
        );

        final result = generator.generateIntent(intentInfo);

        expect(result, isNot(contains('taskapp')));
        expect(result, isNot(contains('urlScheme')));
        expect(result, isNot(contains('URLComponents')));
      });

      test('ignores iOS-specific resultDialogTemplate field', () {
        final intentInfo = IntentInfo(
          className: 'CreateTaskIntent',
          identifier: 'com.example.createTask',
          title: 'Create Task',
          implementation: IntentImplementationType.dart,
          parameters: [
            IntentParamInfo(
              fieldName: 'title',
              dartType: 'String',
              title: 'Task Title',
              isOptional: false,
            ),
          ],
          resultDialogTemplate: 'Created task "{title}"',
        );

        final result = generator.generateIntent(intentInfo);

        expect(result, isNot(contains('ProvidesDialog')));
        expect(result, isNot(contains('dialog')));
      });

      test('ignores iOS-specific parameterSummary field', () {
        final intentInfo = IntentInfo(
          className: 'CreateTaskIntent',
          identifier: 'com.example.createTask',
          title: 'Create Task',
          implementation: IntentImplementationType.dart,
          parameters: [
            IntentParamInfo(
              fieldName: 'title',
              dartType: 'String',
              title: 'Task Title',
              isOptional: false,
            ),
          ],
          parameterSummary: 'Create {title}',
        );

        final result = generator.generateIntent(intentInfo);

        expect(result, isNot(contains('parameterSummary')));
        expect(result, isNot(contains('Summary(')));
      });

      test('generates intent with IntentFile parameter as String', () {
        final intentInfo = IntentInfo(
          className: 'CreatePostIntent',
          identifier: 'com.example.createPost',
          title: 'Create Post',
          implementation: IntentImplementationType.dart,
          parameters: [
            IntentParamInfo(
              fieldName: 'text',
              dartType: 'String',
              title: 'Text',
              isOptional: false,
            ),
            IntentParamInfo(
              fieldName: 'image',
              dartType: 'IntentFile?',
              title: 'Image',
              isOptional: true,
              fileType: 'public.image',
            ),
          ],
        );

        final result = generator.generateIntent(intentInfo);

        // IntentFile should be mapped to String
        expect(result, contains('image: String? = null'));
        expect(result, isNot(contains('IntentFile')));
        // File params should be wrapped in a map with path, mimeType, filename
        expect(result, contains('"path" to image'));
        expect(
          result,
          contains(
            '"mimeType" to java.net.URLConnection.guessContentTypeFromName(image)',
          ),
        );
        expect(result, contains('"filename" to java.io.File(image).name'));
      });

      test('generates intent with required IntentFile parameter', () {
        final intentInfo = IntentInfo(
          className: 'UploadIntent',
          identifier: 'com.example.upload',
          title: 'Upload File',
          implementation: IntentImplementationType.dart,
          parameters: [
            IntentParamInfo(
              fieldName: 'file',
              dartType: 'IntentFile',
              title: 'File',
              isOptional: false,
              fileType: 'public.data',
            ),
          ],
        );

        final result = generator.generateIntent(intentInfo);

        // IntentFile should be mapped to String
        expect(result, contains('file: String'));
        expect(result, isNot(contains('IntentFile')));
        // Required file param should also include mimeType and filename
        expect(result, contains('"path" to file'));
        expect(
          result,
          contains(
            '"mimeType" to java.net.URLConnection.guessContentTypeFromName(file)',
          ),
        );
        expect(result, contains('"filename" to java.io.File(file).name'));
      });

      test('marks optional parameters in KDoc', () {
        final intentInfo = IntentInfo(
          className: 'CreateTaskIntent',
          identifier: 'com.example.createTask',
          title: 'Create Task',
          implementation: IntentImplementationType.dart,
          parameters: [
            IntentParamInfo(
              fieldName: 'title',
              dartType: 'String',
              title: 'Task Title',
              isOptional: false,
            ),
            IntentParamInfo(
              fieldName: 'note',
              dartType: 'String?',
              title: 'Note',
              isOptional: true,
            ),
          ],
        );

        final result = generator.generateIntent(intentInfo);

        expect(result, contains('@param title Task Title'));
        expect(result, contains('@param note Note (optional)'));
      });
    });

    group('generateEntity', () {
      test('generates basic @AppFunctionSerializable data class', () {
        final entityInfo = EntityInfo(
          className: 'TaskEntity',
          identifier: 'com.example.task',
          title: 'Task',
          pluralTitle: 'Tasks',
          properties: [
            EntityPropertyInfo(
              fieldName: 'id',
              dartType: 'String',
              role: EntityPropertyRole.id,
            ),
            EntityPropertyInfo(
              fieldName: 'title',
              dartType: 'String',
              role: EntityPropertyRole.title,
            ),
          ],
        );

        final result = generator.generateEntity(entityInfo);

        expect(
          result,
          contains('import androidx.appfunctions.AppFunctionSerializable'),
        );
        expect(
          result,
          contains('@AppFunctionSerializable(isDescribedByKDoc = true)'),
        );
        expect(result, contains('data class TaskEntity('));
        expect(result, contains('val id: String'));
        expect(result, contains('val title: String'));
      });

      test('generates KDoc with description', () {
        final entityInfo = EntityInfo(
          className: 'TaskEntity',
          identifier: 'com.example.task',
          title: 'Task',
          pluralTitle: 'Tasks',
          description: 'A task in your task list',
          properties: [
            EntityPropertyInfo(
              fieldName: 'id',
              dartType: 'String',
              role: EntityPropertyRole.id,
            ),
          ],
        );

        final result = generator.generateEntity(entityInfo);

        expect(result, contains(' * A task in your task list'));
      });

      test('generates KDoc with title when no description', () {
        final entityInfo = EntityInfo(
          className: 'TaskEntity',
          identifier: 'com.example.task',
          title: 'Task',
          pluralTitle: 'Tasks',
          properties: [
            EntityPropertyInfo(
              fieldName: 'id',
              dartType: 'String',
              role: EntityPropertyRole.id,
            ),
          ],
        );

        final result = generator.generateEntity(entityInfo);

        expect(result, contains(' * Task'));
      });

      test('generates KDoc with multiline description for entity', () {
        final entityInfo = EntityInfo(
          className: 'TaskEntity',
          identifier: 'com.example.task',
          title: 'Task',
          pluralTitle: 'Tasks',
          description: 'A task in your task list.\nTasks can have subtasks.',
          properties: [
            EntityPropertyInfo(
              fieldName: 'id',
              dartType: 'String',
              role: EntityPropertyRole.id,
            ),
          ],
        );

        final result = generator.generateEntity(entityInfo);

        expect(
          result,
          contains(
            ' * A task in your task list.\n'
            ' * Tasks can have subtasks.',
          ),
        );
      });

      test('generates nullable property with default null', () {
        final entityInfo = EntityInfo(
          className: 'TaskEntity',
          identifier: 'com.example.task',
          title: 'Task',
          pluralTitle: 'Tasks',
          properties: [
            EntityPropertyInfo(
              fieldName: 'id',
              dartType: 'String',
              role: EntityPropertyRole.id,
            ),
            EntityPropertyInfo(
              fieldName: 'subtitle',
              dartType: 'String?',
              role: EntityPropertyRole.subtitle,
            ),
          ],
        );

        final result = generator.generateEntity(entityInfo);

        expect(result, contains('val subtitle: String? = null'));
      });

      test('only includes id, title, subtitle roles as data class fields', () {
        final entityInfo = EntityInfo(
          className: 'TaskEntity',
          identifier: 'com.example.task',
          title: 'Task',
          pluralTitle: 'Tasks',
          properties: [
            EntityPropertyInfo(
              fieldName: 'id',
              dartType: 'String',
              role: EntityPropertyRole.id,
            ),
            EntityPropertyInfo(
              fieldName: 'title',
              dartType: 'String',
              role: EntityPropertyRole.title,
            ),
            EntityPropertyInfo(
              fieldName: 'iconName',
              dartType: 'String?',
              role: EntityPropertyRole.image,
            ),
            EntityPropertyInfo(
              fieldName: 'defaultQuery',
              dartType: 'String',
              role: EntityPropertyRole.defaultQuery,
            ),
          ],
        );

        final result = generator.generateEntity(entityInfo);

        expect(result, contains('val id: String'));
        expect(result, contains('val title: String'));
        // Image and defaultQuery should be skipped
        expect(result, isNot(contains('iconName')));
        expect(result, isNot(contains('defaultQuery')));
      });

      test('uses a property description as its KDoc text', () {
        final result = generator.generateEntity(
          const EntityInfo(
            className: 'TaskEntity',
            identifier: 'com.example.task',
            title: 'Task',
            pluralTitle: 'Tasks',
            properties: [
              EntityPropertyInfo(
                fieldName: 'id',
                dartType: 'String',
                role: EntityPropertyRole.id,
              ),
              EntityPropertyInfo(
                fieldName: 'title',
                dartType: 'String',
                role: EntityPropertyRole.title,
                exposeAsProperty: true,
                propertyDescription: 'What has to be done',
              ),
            ],
          ),
        );
        expect(result, contains('@param id The unique identifier.'));
        expect(result, contains('@param title What has to be done'));
      });

      test('generates KDoc @param for each data class field', () {
        final entityInfo = EntityInfo(
          className: 'TaskEntity',
          identifier: 'com.example.task',
          title: 'Task',
          pluralTitle: 'Tasks',
          properties: [
            EntityPropertyInfo(
              fieldName: 'id',
              dartType: 'String',
              role: EntityPropertyRole.id,
            ),
            EntityPropertyInfo(
              fieldName: 'title',
              dartType: 'String',
              role: EntityPropertyRole.title,
            ),
            EntityPropertyInfo(
              fieldName: 'subtitle',
              dartType: 'String?',
              role: EntityPropertyRole.subtitle,
            ),
          ],
        );

        final result = generator.generateEntity(entityInfo);

        expect(result, contains('@param id The unique identifier.'));
        expect(result, contains('@param title The display title.'));
        expect(
          result,
          contains('@param subtitle The subtitle or description.'),
        );
      });
    });

    group('generateEnum', () {
      test('generates basic Kotlin enum class', () {
        final enumInfo = EnumInfo(
          className: 'TaskPriority',
          identifier: 'com.example.taskPriority',
          title: 'Priority',
          cases: [
            EnumCaseInfo(name: 'high', displayTitle: 'High'),
            EnumCaseInfo(name: 'medium', displayTitle: 'Medium'),
            EnumCaseInfo(name: 'low', displayTitle: 'Low'),
          ],
        );

        final result = generator.generateEnum(enumInfo);

        expect(result, contains('/**'));
        expect(result, contains(' * Priority'));
        expect(result, contains(' */'));
        expect(
          result,
          contains('enum class TaskPriority(val value: String) {'),
        );
        expect(result, contains('/** High */'));
        expect(result, contains('HIGH("high"),'));
        expect(result, contains('/** Medium */'));
        expect(result, contains('MEDIUM("medium"),'));
        expect(result, contains('/** Low */'));
        expect(result, contains('LOW("low");'));
      });

      test('generates companion object with fromValue', () {
        final enumInfo = EnumInfo(
          className: 'TaskPriority',
          identifier: 'com.example.taskPriority',
          title: 'Priority',
          cases: [EnumCaseInfo(name: 'high', displayTitle: 'High')],
        );

        final result = generator.generateEnum(enumInfo);

        expect(result, contains('companion object {'));
        expect(result, contains('fun fromValue(value: String): TaskPriority?'));
        expect(result, contains('entries.find { it.value == value }'));
      });

      test('converts camelCase to UPPER_SNAKE_CASE', () {
        final enumInfo = EnumInfo(
          className: 'TaskStatus',
          identifier: 'com.example.taskStatus',
          title: 'Status',
          cases: [
            EnumCaseInfo(name: 'inProgress', displayTitle: 'In Progress'),
            EnumCaseInfo(name: 'notStarted', displayTitle: 'Not Started'),
          ],
        );

        final result = generator.generateEnum(enumInfo);

        expect(result, contains('IN_PROGRESS("inProgress"),'));
        expect(result, contains('NOT_STARTED("notStarted");'));
      });
    });

    group('generateBridge', () {
      test('generates AppFunctionsBridge singleton class', () {
        final result = generator.generateBridge();

        expect(
          result,
          contains('class AppFunctionsBridge private constructor'),
        );
        expect(result, contains('private val channel: MethodChannel'));
        expect(result, contains('companion object {'));
        expect(result, contains('fun initialize('));
        expect(result, contains('channel: MethodChannel,'));
        expect(result, contains('fun getInstance(): AppFunctionsBridge'));
        expect(result, contains('suspend fun executeIntent('));
        expect(result, contains('identifier: String'));
        expect(result, contains('params: Map<String, Any?>'));
        expect(result, contains('withContext(Dispatchers.Main)'));
        expect(result, contains('suspendCancellableCoroutine'));
        expect(result, contains('channel.invokeMethod'));
        expect(result, contains('override fun success(result: Any?)'));
        expect(result, contains('override fun error('));
        expect(result, contains('override fun notImplemented()'));
      });

      test('maps Dart error codes to AppFunctions exceptions', () {
        final result = generator.generateBridge();

        expect(result, contains('private fun toAppFunctionException('));
        expect(result, contains('): AppFunctionException = when (code) {'));
        expect(
          result,
          contains(
            'cont.resumeWithException(toAppFunctionException(code, message))',
          ),
        );
        for (final entry
            in KotlinGenerator.appFunctionExceptionByErrorCode.entries) {
          expect(result, contains('"${entry.key}" -> ${entry.value}(message)'));
        }
        expect(
          result,
          contains(
            r'else -> AppFunctionAppUnknownException("$code: $message")',
          ),
        );
        // The old untyped envelope is gone; a typed exception carries the code.
        expect(result, isNot(contains(r'RuntimeException("$code: $message")')));
      });

      test('reports a missing Dart implementation as an app error', () {
        final result = generator.generateBridge();

        expect(
          result,
          contains(
            'AppFunctionAppUnknownException('
            '"executeIntent is not implemented on the Dart side")',
          ),
        );
      });

      test('leaves calls unbounded unless a timeout is opted into', () {
        final result = generator.generateBridge();

        // Unbounded by default, like the iOS bridge: a timed-out handler may
        // still commit its side effect, so the bound must be a deliberate choice.
        expect(result, contains('executionTimeoutMillis: Long? = null'));
        expect(result, isNot(contains('DEFAULT_EXECUTION_TIMEOUT_MILLIS')));
        expect(
          result,
          contains(
            'instance = AppFunctionsBridge(channel, executionTimeoutMillis)',
          ),
        );
        expect(
          result,
          contains(
            'require(executionTimeoutMillis == null || executionTimeoutMillis > 0) {',
          ),
        );
        expect(result, contains('if (longRunning || timeout == null) {'));
        expect(result, contains('withTimeout(timeout) {'));
        // A TimeoutCancellationException is a CancellationException, which the
        // AppFunctions dispatcher would report as "cancelled by the caller".
        expect(result, contains('} catch (e: TimeoutCancellationException) {'));
        expect(
          result,
          contains('"Intent \$identifier timed out after \${timeout}ms", e'),
        );
      });

      test('keeps issue numbers out of the generated KDoc', () {
        final result = generator.generateBridge();

        expect(result, isNot(matches(RegExp(r'\(#\d+'))));
      });

      test('skips the timeout when the caller marks the call longRunning', () {
        final result = generator.generateBridge();

        expect(result, contains('longRunning: Boolean = false'));
        expect(result, contains('if (longRunning || timeout == null) {'));
        // Both paths share one MethodChannel round trip.
        expect(result, contains('private suspend fun awaitDartReply('));
        expect(
          result,
          contains('awaitDartReply(identifier, params, executionId)'),
        );
      });

      test('encodes the Dart reply as JSON, not Map.toString()', () {
        final result = generator.generateBridge();

        expect(result, contains('cont.resume(encodeReply(result))'));
        expect(result, isNot(contains('result?.toString()')));
        expect(
          result,
          contains(
            'else -> JSONObject.wrap(result)?.toString() ?: result.toString()',
          ),
        );
      });

      test('opens a Dart execution scope and forwards cancellation', () {
        final result = generator.generateBridge();

        expect(
          result,
          contains('val executionId = UUID.randomUUID().toString()'),
        );
        // Same reserved key the plugin strips (`intentExecutionIdKey`) and the
        // Swift generator sends.
        expect(
          result,
          contains('"params" to params + ("_executionId" to executionId)'),
        );
        expect(result, contains('cont.invokeOnCancellation { cause ->'));
        expect(result, contains('notifyCancellation(executionId, cause)'));
        expect(
          result,
          contains(
            'val reason = if (cause is TimeoutCancellationException) "timeout" else "cancelled"',
          ),
        );
        // Cancellation handlers may run on any thread; the MethodChannel must
        // be driven from the main one.
        expect(result, contains('Handler(Looper.getMainLooper()).post {'));
        expect(result, contains('"intentCancelled",'));
        expect(
          result,
          contains('mapOf("executionId" to executionId, "reason" to reason)'),
        );
      });
    });

    group('generateAll', () {
      group('non-Dart implementations', () {
        IntentInfo intent(String id, IntentImplementationType type) =>
            IntentInfo(
              className: 'Intent',
              identifier: id,
              title: 'Title',
              implementation: type,
              parameters: [
                IntentParamInfo(
                  fieldName: 'title',
                  title: 'Title',
                  dartType: 'String',
                  isOptional: false,
                ),
              ],
              longRunning: true,
            );

        test('routes a Kotlin-implemented intent to its native handler', () {
          final result = generator.generateAll(
            packageName: 'com.example.app',
            intents: [
              intent('com.example.share', IntentImplementationType.kotlin),
            ],
          );

          expect(result, contains('suspend fun share('));
          expect(
            result,
            contains(
              'return AppFunctionsBridge.executeNative("com.example.share", params)',
            ),
          );
          expect(result, isNot(contains('bridge.executeIntent(')));
          expect(result, isNot(contains('private val bridge')));
        });

        test('leaves Swift-implemented intents out', () {
          final result = generator.generateAll(
            packageName: 'com.example.app',
            intents: [
              intent('com.example.quick', IntentImplementationType.swift),
              intent('com.example.create', IntentImplementationType.dart),
            ],
          );

          expect(result, isNot(contains('com.example.quick')));
          expect(result, isNot(contains('fun quick(')));
          expect(result, contains('suspend fun create('));
        });

        test('emits no AppFunctions class when only Swift intents exist', () {
          final result = generator.generateAll(
            packageName: 'com.example.app',
            intents: [
              intent('com.example.quick', IntentImplementationType.swift),
            ],
          );

          expect(result, isNot(contains('GeneratedAppFunctions')));
          expect(result, isNot(contains('@AppFunctionServiceEntryPoint')));
        });

        test('the bridge keeps a native handler registry', () {
          final result = generator.generateAll(packageName: 'com.example.app');

          expect(
            result,
            contains('import java.util.concurrent.ConcurrentHashMap\n'),
          );
          expect(result, contains('fun registerNativeHandler('));
          expect(
            result,
            contains(
              'suspend fun executeNative(identifier: String, params: Map<String, Any?>): String {',
            ),
          );
          expect(
            result,
            contains(
              '"No Kotlin handler registered for \$identifier. Call AppFunctionsBridge.registerNativeHandler()."',
            ),
          );
        });
      });

      test('imports the timeout and cancellation helpers the bridge uses', () {
        final result = generator.generateAll(packageName: 'com.example.app');

        expect(result, contains('import android.os.Handler\n'));
        expect(result, contains('import android.os.Looper\n'));
        expect(result, contains('import java.util.UUID\n'));
        expect(
          result,
          contains('import kotlinx.coroutines.TimeoutCancellationException\n'),
        );
        expect(result, contains('import kotlinx.coroutines.withTimeout\n'));
      });

      test('generates complete Kotlin file with package declaration', () {
        final result = generator.generateAll(
          packageName: 'com.example.app.generated',
          intents: [
            IntentInfo(
              className: 'CreateTaskIntent',
              identifier: 'com.example.createTask',
              title: 'Create Task',
              implementation: IntentImplementationType.dart,
              parameters: [],
            ),
          ],
        );

        expect(result, contains('package com.example.app.generated'));
      });

      test('includes correct imports for intents', () {
        final result = generator.generateAll(
          packageName: 'com.example.app',
          intents: [
            IntentInfo(
              className: 'GreetIntent',
              identifier: 'com.example.greet',
              title: 'Greet',
              implementation: IntentImplementationType.dart,
              parameters: [],
            ),
          ],
        );

        expect(
          result,
          contains('import androidx.appfunctions.AppFunctionDeclaration\n'),
        );
        expect(
          result,
          contains('import androidx.appfunctions.AppFunctionService\n'),
        );
        expect(
          result,
          contains('import androidx.appfunctions.AppFunctionServiceEntryPoint'),
        );
        expect(result, isNot(contains('AppFunctionContext')));
        expect(result, isNot(contains('androidx.appfunctions.service')));
        expect(
          result,
          contains('import io.flutter.plugin.common.MethodChannel'),
        );
        expect(result, contains('import kotlinx.coroutines.Dispatchers'));
        expect(result, contains('import org.json.JSONObject'));
      });

      test('imports the AppFunctions exceptions the bridge raises', () {
        // The bridge is emitted even without intents, so the imports are too.
        final result = generator.generateAll(packageName: 'com.example.app');

        expect(
          result,
          contains('import androidx.appfunctions.AppFunctionException\n'),
        );
        expect(
          result,
          contains(
            'import androidx.appfunctions.AppFunctionAppUnknownException\n',
          ),
        );
        for (final exception
            in KotlinGenerator.appFunctionExceptionByErrorCode.values) {
          expect(result, contains('import androidx.appfunctions.$exception\n'));
        }
      });

      test('includes AppFunctionSerializable import for entities', () {
        final result = generator.generateAll(
          packageName: 'com.example.app',
          entities: [
            EntityInfo(
              className: 'TaskEntity',
              identifier: 'com.example.task',
              title: 'Task',
              pluralTitle: 'Tasks',
              properties: [
                EntityPropertyInfo(
                  fieldName: 'id',
                  dartType: 'String',
                  role: EntityPropertyRole.id,
                ),
              ],
            ),
          ],
        );

        expect(
          result,
          contains('import androidx.appfunctions.AppFunctionSerializable'),
        );
      });

      test('generates enums before intents', () {
        final result = generator.generateAll(
          packageName: 'com.example.app',
          enums: [
            EnumInfo(
              className: 'TaskPriority',
              identifier: 'com.example.taskPriority',
              title: 'Priority',
              cases: [EnumCaseInfo(name: 'high', displayTitle: 'High')],
            ),
          ],
          intents: [
            IntentInfo(
              className: 'CreateTaskIntent',
              identifier: 'com.example.createTask',
              title: 'Create Task',
              implementation: IntentImplementationType.dart,
              parameters: [],
            ),
          ],
        );

        final enumIndex = result.indexOf('enum class TaskPriority');
        final intentIndex = result.indexOf('class GeneratedAppFunctions');
        expect(enumIndex, lessThan(intentIndex));
      });

      test('generates entities before bridge', () {
        final result = generator.generateAll(
          packageName: 'com.example.app',
          entities: [
            EntityInfo(
              className: 'TaskEntity',
              identifier: 'com.example.task',
              title: 'Task',
              pluralTitle: 'Tasks',
              properties: [
                EntityPropertyInfo(
                  fieldName: 'id',
                  dartType: 'String',
                  role: EntityPropertyRole.id,
                ),
              ],
            ),
          ],
          intents: [
            IntentInfo(
              className: 'GreetIntent',
              identifier: 'com.example.greet',
              title: 'Greet',
              implementation: IntentImplementationType.dart,
              parameters: [],
            ),
          ],
        );

        final entityIndex = result.indexOf('data class TaskEntity');
        final bridgeIndex = result.indexOf('class AppFunctionsBridge');
        expect(entityIndex, lessThan(bridgeIndex));
      });

      test('generates GeneratedAppFunctions class wrapping all intents', () {
        final result = generator.generateAll(
          packageName: 'com.example.app',
          intents: [
            IntentInfo(
              className: 'CreateTaskIntent',
              identifier: 'com.example.createTask',
              title: 'Create Task',
              implementation: IntentImplementationType.dart,
              parameters: [
                IntentParamInfo(
                  fieldName: 'title',
                  dartType: 'String',
                  title: 'Task Title',
                  isOptional: false,
                ),
              ],
            ),
            IntentInfo(
              className: 'CompleteTaskIntent',
              identifier: 'com.example.completeTask',
              title: 'Complete Task',
              implementation: IntentImplementationType.dart,
              parameters: [],
            ),
          ],
        );

        expect(
          result,
          contains(
            '@AppFunctionServiceEntryPoint(\n'
            '    serviceName = "GeneratedAppFunctionService",\n'
            '    appFunctionXmlFileName = "generated_app_functions",\n'
            ')\n'
            'abstract class GeneratedAppFunctions : AppFunctionService() {',
          ),
        );
        expect(result, contains('get() = AppFunctionsBridge.getInstance()'));
        expect(result, contains('suspend fun createTask('));
        expect(result, contains('suspend fun completeTask('));
      });

      test('gates GeneratedAppFunctions behind @RequiresApi(36)', () {
        // androidx.appfunctions.AppFunctionService is @RequiresApi(36). Without
        // this gate Android lint fails (NewApi) for any host whose minSdk is
        // below Android 16, which is every published app that did not raise
        // minSdk just for AppFunctions.
        final result = generator.generateAll(
          packageName: 'com.example.app',
          intents: [
            IntentInfo(
              className: 'GreetIntent',
              identifier: 'com.example.greet',
              title: 'Greet',
              implementation: IntentImplementationType.dart,
              parameters: [],
            ),
          ],
        );

        expect(KotlinGenerator.appFunctionsMinApiLevel, 36);
        expect(result, contains('import androidx.annotation.RequiresApi\n'));
        expect(
          result,
          contains(
            '@RequiresApi(36)\n'
            '@AppFunctionServiceEntryPoint(\n',
          ),
        );
        // The KDoc tells the host which manifest switch keeps the service off
        // below API 36 and that it is required; the name must match the bool
        // the plugin ships.
        expect(
          KotlinGenerator.serviceEnabledBoolResource,
          'app_intents_app_functions_service_enabled',
        );
        expect(
          result,
          contains(
            ' * must set `android:enabled="@bool/app_intents_app_functions_service_enabled"`.\n'
            ' * The attribute is required: without it the exported service stays enabled\n'
            ' * below API 36, where another app could bind it and crash this app\n'
            ' * on class load.\n',
          ),
        );
      });

      test('generates combined output with all types', () {
        final result = generator.generateAll(
          packageName: 'com.example.app',
          enums: [
            EnumInfo(
              className: 'TaskPriority',
              identifier: 'com.example.taskPriority',
              title: 'Priority',
              cases: [
                EnumCaseInfo(name: 'high', displayTitle: 'High'),
                EnumCaseInfo(name: 'low', displayTitle: 'Low'),
              ],
            ),
          ],
          entities: [
            EntityInfo(
              className: 'TaskEntity',
              identifier: 'com.example.task',
              title: 'Task',
              pluralTitle: 'Tasks',
              properties: [
                EntityPropertyInfo(
                  fieldName: 'id',
                  dartType: 'String',
                  role: EntityPropertyRole.id,
                ),
                EntityPropertyInfo(
                  fieldName: 'title',
                  dartType: 'String',
                  role: EntityPropertyRole.title,
                ),
              ],
            ),
          ],
          intents: [
            IntentInfo(
              className: 'CreateTaskIntent',
              identifier: 'com.example.createTask',
              title: 'Create Task',
              implementation: IntentImplementationType.dart,
              parameters: [
                IntentParamInfo(
                  fieldName: 'title',
                  dartType: 'String',
                  title: 'Task Title',
                  isOptional: false,
                ),
              ],
            ),
          ],
        );

        expect(result, contains('package com.example.app'));
        expect(result, contains('enum class TaskPriority'));
        expect(result, contains('data class TaskEntity'));
        expect(result, contains('class AppFunctionsBridge'));
        expect(result, contains('class GeneratedAppFunctions'));
      });

      test('does not generate AppFunctions class when no intents', () {
        final result = generator.generateAll(
          packageName: 'com.example.app',
          entities: [
            EntityInfo(
              className: 'TaskEntity',
              identifier: 'com.example.task',
              title: 'Task',
              pluralTitle: 'Tasks',
              properties: [
                EntityPropertyInfo(
                  fieldName: 'id',
                  dartType: 'String',
                  role: EntityPropertyRole.id,
                ),
              ],
            ),
          ],
        );

        expect(result, isNot(contains('class GeneratedAppFunctions')));
        expect(result, isNot(contains('AppFunctionServiceEntryPoint')));
        expect(result, isNot(contains('RequiresApi')));
        expect(
          result,
          isNot(
            contains('import androidx.appfunctions.AppFunctionDeclaration\n'),
          ),
        );
      });
    });
  });
}
