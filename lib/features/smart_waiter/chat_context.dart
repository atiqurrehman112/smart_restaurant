import 'dart:convert';

import '../catalog/models/menu_models.dart';
import 'meal_request.dart';

/// A pointer to a particular card in its original shortlist. Keep this
/// independent of the transcript, provider history and current menu order.
class ChatFocus {
  const ChatFocus(
    this.keys,
    this.index,
    this.meal, {
    this.part = 'whole',
    this.topic,
    this.sizeId,
  });

  final List<String> keys;
  final int index;
  final MealRequest? meal;
  final String part;
  final String? topic, sizeId;
  String get key => keys[index];
  List<String> get roles => meal == null
      ? ['dish']
      : [
          'main',
          if (meal!.drink != null) 'drink',
          if (meal!.side != null) 'side',
        ].take((jsonDecode(key) as List).length).toList();

  ChatFocus discussing(String part, String? topic) =>
      ChatFocus(keys, index, meal, part: part, topic: topic, sizeId: sizeId);
}

class ChatMemory {
  final _visited = <ChatFocus>[];
  ChatFocus? get current => _visited.lastOrNull;
  ChatFocus? get previous =>
      _visited.length < 2 ? null : _visited[_visited.length - 2];

  void select(ChatFocus next) {
    if (current?.key == next.key) _visited.removeLast();
    _visited.add(next);
    if (_visited.length > 24) _visited.removeAt(0);
  }

  void clear() => _visited.clear();
  ChatMemory snapshot() => ChatMemory().._visited.addAll(_visited);

  // No dish IDs, menu text, prices, health details or manual filter values.
  Map<String, dynamic>? get hint {
    final active = current;
    if (active == null) return null;
    return {
      'kind': active.roles.join('+'),
      'selected': active.index + 1,
      'previous': previous != null,
      'part': active.part,
      if (active.topic != null) 'topic': active.topic,
    };
  }

  ChatFocus? target(FollowUp plan, int ordinal) {
    final group = plan.previous ? previous : current;
    if (group == null || ordinal > group.keys.length) return null;
    if (ordinal > 0 && ordinal != group.index + 1) {
      return ChatFocus(group.keys, ordinal - 1, group.meal);
    }
    return group;
  }
}

/// Both interpreters produce the same small set of operations. No generated
/// text, totals or catalogue references are executable.
class FollowUp {
  const FollowUp(
    this.operation, {
    this.metric,
    this.part,
    this.previous = false,
  });
  final String operation;
  final String? metric, part;
  final bool previous;

  static FollowUp? parse(dynamic data) {
    if (data is! Map) return null;
    final op = data['operation'], metric = data['metric'], part = data['part'];
    if (!const {'inspect', 'recall', 'replace', 'cheaper'}.contains(op) ||
        !const {null, 'whole', 'drink', 'side', 'main'}.contains(part) ||
        (op == 'inspect' &&
            metric != 'price' &&
            !Nutrition.metrics.contains(metric)) ||
        (op == 'replace' && (part == null || part == 'whole'))) {
      return null;
    }
    return FollowUp(
      op,
      metric: op == 'inspect' ? metric : null,
      part: part,
      previous: data['previous'] == true,
    );
  }
}
