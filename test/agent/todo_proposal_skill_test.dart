import 'package:dart_agent_core/dart_agent_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/agent/skills/propose_todo/todo_proposal_skill.dart';
import 'package:memex/data/model/chat_artifact.dart';

import '../helpers/tool_dispatch.dart';

void main() {
  test('creates only an artifact and retains an ambiguous weekday', () async {
    final tool = TodoProposalSkill().tools!.single;
    final result = await callTool<AgentToolResult>(tool, {
      'title': 'Enviar relatório',
      'date_state': 'ambiguous',
      'date_phrase': 'sexta',
      'time_state': 'unspecified',
    });

    final rawArtifact = result.metadata!['artifact'] as Map;
    final artifact = ChatArtifact.fromJson(
      Map<String, dynamic>.from(rawArtifact),
    );

    expect(artifact?.kind, ChatArtifact.kindTodoProposal);
    expect(artifact?.todoProposal?.datePhrase, 'sexta');
    expect(artifact?.todoProposal?.dueDate, isNull);
  });

  test('accepts blank optional fields, which some models always send',
      () async {
    final tool = TodoProposalSkill().tools!.single;
    final result = await callTool<AgentToolResult>(tool, {
      'title': 'Revisar contrato',
      'date_state': 'unspecified',
      'due_date': '',
      'date_phrase': '',
      'time_state': 'unspecified',
      'due_time': ' ',
      'time_phrase': '',
    });

    final proposal = ChatArtifact.fromJson(
      Map<String, dynamic>.from(result.metadata!['artifact'] as Map),
    )!
        .todoProposal!;
    expect(proposal.title, 'Revisar contrato');
    expect(proposal.dueDate, isNull);
    expect(proposal.dueTime, isNull);
  });

  test('keeps an explicit date and time', () async {
    final tool = TodoProposalSkill().tools!.single;
    final result = await callTool<AgentToolResult>(tool, {
      'title': 'Consulta',
      'date_state': 'explicit',
      'due_date': '2027-01-08',
      'date_phrase': '',
      'time_state': 'explicit',
      'due_time': '14:30',
      'time_phrase': '',
    });

    final proposal = ChatArtifact.fromJson(
      Map<String, dynamic>.from(result.metadata!['artifact'] as Map),
    )!
        .todoProposal!;
    expect(proposal.dueDate, '2027-01-08');
    expect(proposal.dueTime, '14:30');
  });
}
