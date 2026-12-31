import 'package:dart_agent_core/dart_agent_core.dart';

/// Calls [tool] the way `StatefulAgent` does: positional arguments follow the
/// order of the schema `properties`, whatever the executable declares.
Future<T> callTool<T>(Tool tool, Map<String, dynamic> args) async {
  final result = _invokeTool(tool, args);
  if (result is Future) {
    return await result as T;
  }
  return result as T;
}

dynamic _invokeTool(Tool tool, Map<String, dynamic> args) {
  if (tool.parameterMode == ToolParameterMode.object) {
    return tool.executable!(args);
  }

  final positionalArgs = <dynamic>[];
  final namedArgs = <Symbol, dynamic>{};
  final properties = tool.parameters['properties'];
  if (properties is! Map) {
    return Function.apply(tool.executable!, positionalArgs, namedArgs);
  }

  for (final entry in properties.entries) {
    final key = entry.key.toString();
    if (args.containsKey(key)) {
      final value = _castToolValue(args[key], entry.value);
      if (tool.namedParameters.contains(key)) {
        namedArgs[Symbol(key)] = value;
      } else {
        positionalArgs.add(value);
      }
    } else if (!tool.namedParameters.contains(key)) {
      positionalArgs.add(null);
    }
  }

  return Function.apply(tool.executable!, positionalArgs, namedArgs);
}

dynamic _castToolValue(dynamic value, dynamic schema) {
  if (schema is! Map) return value;
  final type = schema['type'];
  if (type == 'array' && value is List) {
    final itemType = schema['items'] is Map ? schema['items']['type'] : null;
    if (itemType == 'string') return value.cast<String>();
    if (itemType == 'integer') {
      return value.map((e) => (e as num).toInt()).toList();
    }
    if (itemType == 'number') {
      return value.map((e) => (e as num).toDouble()).toList();
    }
    if (itemType == 'boolean') return value.cast<bool>();
  } else if (type == 'integer' && value is num) {
    return value.toInt();
  } else if (type == 'number' && value is num) {
    return value.toDouble();
  }
  return value;
}
