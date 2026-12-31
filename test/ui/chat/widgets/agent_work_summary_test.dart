import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/l10n/app_localizations_ext.dart';
import 'package:memex/ui/chat/widgets/agent_work_summary.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AgentChatCopy copy;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
    copy = UserStorage.l10n.agentChat;
  });

  AgentWorkStep step(String tool, [Object? args]) =>
      (toolName: tool, args: args is String ? args : jsonEncode(args ?? {}));
  AgentWorkStep read(String path) => step('Read', {'file_path': path});

  test('counts each file once and splits records from notes', () {
    expect(
      describeAgentWork([
        read('/w/PKM/a.md'),
        read('/w/PKM/a.md'),
        read('/w/Cards/2026/01/1.yaml'),
        step('BatchRead', {
          'file_patterns': ['/w/PKM/b.md', '/w/PKM/c.md'],
        }),
      ], copy),
      'Li 1 registro e 3 notas',
    );
  });

  test('says what changed after what was read', () {
    expect(
      describeAgentWork([
        read('/w/PKM/a.md'),
        step('save_timeline_card', {'fact_id': 'f1'}),
        step('create_todo_proposal'),
      ], copy),
      'Li 1 nota, sugeri 1 tarefa, atualizei 1 registro',
    );
  });

  test('a pattern counts as a search, never as one file', () {
    expect(
      describeAgentWork([
        step('BatchRead', {
          'file_patterns': ['/w/PKM/**/*.md'],
        }),
      ], copy),
      'Procurei nos seus registros',
    );
  });

  test('unknown tools, other folders and broken arguments claim nothing', () {
    expect(
      describeAgentWork([
        step('mystery_tool'),
        read('/w/_System/config.yaml'),
        step('read', '{broken'),
      ], copy),
      isNull,
    );
  });
}
