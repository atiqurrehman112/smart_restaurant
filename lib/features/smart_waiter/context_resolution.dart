part of 'conversation.dart';

// Resolve references after the asynchronous request. Retain the current
// hard constraints, even when the diner reopens an older carousel.
extension _ResolveFocus on WaiterConversation {
  void _respondToFocus(
    ChatMemory memory,
    FollowUp plan,
    MenuCatalogue menu,
    String message,
    Language lang, {
    required int ordinal,
    required bool share,
    required String question,
    required String notice,
    int? retrySeconds,
  }) {
    final target = memory.target(plan, ordinal);
    final meal = target?.meal;
    final part =
        plan.part ??
        (plan.operation == 'inspect' ? target?.part : null) ??
        'whole';
    final constraints = Preferences(
      budget: preferences.budget,
      avoid: preferences.avoid,
      limits: preferences.limits,
    );

    void finish({
      String? failure,
      List<String> picks = const [],
      ChatFocus? focus,
      Preferences? display,
      MealRequest? pairing,
    }) {
      _append(
        WaiterTurn(
          message,
          'details',
          lang,
          ordinal: ordinal,
          share: share,
          notice: notice,
          retrySeconds: retrySeconds,
          followUp: plan,
          focus: focus,
          failure: failure,
          question: failure == null ? question : '',
          picks: picks,
          meal: pairing ?? meal,
          preferences: display ?? constraints,
        ),
      );
    }

    if (target == null) return finish(failure: 'reference');
    final component = target.roles.indexOf(part);
    if (part != 'whole' && component < 0 && !(meal == null && part == 'main')) {
      return finish(failure: 'course');
    }
    final selection = meal == null
        ? null
        : MealPlanner(
            menu,
            meal,
            constraints,
          ).resolve([target.key]).firstOrNull;
    final dish = meal != null
        ? null
        : constraints
              .matches(menu)
              .where((item) => item.id == target.key)
              .firstOrNull;
    if (selection == null && dish == null) {
      return finish(failure: 'unavailable');
    }
    final price = dish == null
        ? selection!.total
        : dishPrice(dish, constraints, target.sizeId);
    if (price == null) return finish(failure: 'unavailable');

    if (plan.operation == 'inspect' || plan.operation == 'recall') {
      return finish(
        picks: [target.key],
        focus: target.discussing(part, plan.metric),
      );
    }

    final cheaper = plan.operation == 'cheaper';
    if (!cheaper && selection == null) return finish(failure: 'course');
    // Only this search is strictly cheaper. Do not overwrite the diner's
    // spending limit for later substitutions.
    final display = Preferences(
      budget: cheaper ? price - 1 : preferences.budget,
      avoid: preferences.avoid,
      limits: preferences.limits,
      sort: cheaper ? 'price' : preferences.sort,
      term: meal == null ? preferences.term : '',
    );
    var pairing = meal;
    final List<String> picks;
    if (selection == null) {
      picks = _ranked(display, menu)
          .where((id) => id != target.key)
          .take(WaiterConversation.pageSize)
          .toList();
    } else {
      if (component >= 0) {
        pairing = MealRequest(
          main: part == 'main' ? 'any' : meal!.main,
          drink: part == 'drink' ? 'any' : meal!.drink,
          side: part == 'side' ? 'any' : meal!.side,
          spicy: meal!.spicy,
        );
      }
      final matches = MealPlanner(menu, pairing!, display).search(
        {..._rejected, target.key},
        limit: WaiterConversation.pageSize,
        accept: (candidate) {
          if (candidate.parts.length != selection.parts.length) return false;
          if (component < 0) return true;
          for (final (i, p) in candidate.parts.indexed) {
            final old = selection.parts[i];
            if (i == component) {
              if (p.item.id == old.item.id) return false;
            } else if (p.item.id != old.item.id || p.size?.id != old.size?.id) {
              return false;
            }
          }
          return true;
        },
      );
      picks = matches.options.map((choice) => choice.key).toList();
    }
    if (picks.isEmpty) return finish(failure: plan.operation);
    _meal = pairing;
    _shown.add(target.key);
    finish(
      picks: picks,
      display: display,
      pairing: pairing,
      focus: ChatFocus(picks, 0, pairing, part: part),
    );
  }
}

/// One serving of the selected size, or the least expensive available
/// size when the customer hasn't chosen one. Never silently change a size.
int? dishPrice(MenuItem item, Preferences preferences, String? selected) {
  if (item.sizes.isEmpty) return selected == null ? item.priceMinor : null;
  final sizes = preferences
      .sizes(item)
      .where((s) => selected == null || s.id == selected);
  if (sizes.isEmpty) return null;
  return item.priceMinor +
      sizes.map((s) => s.priceDeltaMinor).reduce((a, b) => a < b ? a : b);
}
