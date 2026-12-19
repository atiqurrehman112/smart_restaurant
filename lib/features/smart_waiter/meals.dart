import 'dart:convert';

import '../cart/cart_item.dart';
import '../catalog/models/menu_models.dart';
import 'meal_request.dart';
import 'recommendations.dart';

enum MealIssue { unavailable, metadata, restrictions, budget, exhausted }

class MealChoice {
  MealChoice(this.parts);
  final List<CartItem> parts;
  int get total => parts.fold(0, (sum, line) => sum + line.totalMinor);
  // Preserve ordinals and option identities across live catalogue updates.
  late final String key = jsonEncode([
    for (final p in parts) [p.item.id, p.size?.id],
  ]);
  late final Map<String, num> facts = {
    for (final k in Nutrition.metrics)
      if (parts.every((p) => p.item.nutrition.values.containsKey(k)))
        k: parts.fold<num>(0, (sum, p) => sum + p.item.nutrition.values[k]!),
  };
  bool get chilli => _chilli.hasMatch(_text(parts.first.item));
  bool matches(MealRequest request) =>
      _matches(parts.first.item, request.main) &&
      (request.drink == null ||
          parts.length > 1 && _matches(parts[1].item, request.drink!)) &&
      (request.side == null ||
          parts.length > 1 && _matches(parts.last.item, request.side!));
}

final _chilli = RegExp(
  r'\b(spicy|chill?i|jalape[nñ]o|hot sauce|fiery|peri.peri)\b|مرچ|تیز مصالح',
);
String _text(MenuItem item) =>
    '${item.name} ${item.description} ${item.nutrition.ingredients ?? ""}'
        .toLowerCase();
bool _matches(MenuItem item, String term) =>
    term == 'any' || term.split(' ').every(_text(item).contains);

enum _Course { main, drink, side }

_Course? _course(MenuCategory category) {
  final label = '${category.id} ${category.name}'.toLowerCase();
  if (RegExp(r'\b(drinks?|beverages?|juices?|mocktails?)\b').hasMatch(label)) {
    return _Course.drink;
  }
  if (RegExp(r'\b(sides?|starters?|snacks?|appetizers?)\b').hasMatch(label)) {
    return _Course.side;
  }
  if (RegExp(r'\b(desserts?|sweets?|extras?|sauces?)\b').hasMatch(label)) {
    return null;
  }
  return _Course.main;
}

CartItem _portion(MenuItem item) {
  final sizes = item.sizes.where((s) => s.available).toList()
    ..sort((a, b) => a.priceDeltaMinor.compareTo(b.priceDeltaMinor));
  return CartItem(id: '', item: item, quantity: 1, size: sizes.firstOrNull);
}

class MealResults {
  const MealResults(this.options, {this.issue, this.hasAlternatives = false});
  final List<MealChoice> options;
  final MealIssue? issue;
  final bool hasAlternatives;
}

/// All facts are re-derived from the current catalogue. No cached prices,
/// nutrition or model-supplied totals can enter the cart.
class MealPlanner {
  MealPlanner(this.menu, this.request, this.filters);
  final MenuCatalogue menu;
  final MealRequest request;
  final Preferences filters;
  late final _courses = {for (final c in menu.categories) c.id: _course(c)};
  late final _eligible = Preferences(avoid: filters.avoid)
      .matches(menu)
      .map(_portion)
      .toList();
  late final _roles = [
    _Course.main,
    if (request.drink != null) _Course.drink,
    if (request.side != null) _Course.side,
  ];

  // Recheck at most four saved selections, without repeating the search.
  List<MealChoice> resolve(List<String> keys) {
    final live = {for (final p in _eligible) p.item.id: p};
    final result = <MealChoice>[];
    for (final key in keys) {
      final refs = jsonDecode(key) as List;
      final parts = <CartItem>[];
      for (final (i, ref) in refs.indexed) {
        final part = live[ref[0]];
        if (part == null ||
            part.size?.id != ref[1] ||
            _courses[part.item.categoryId] != _roles[i]) {
          break;
        }
        parts.add(part);
      }
      if (parts.length != refs.length) continue;
      final choice = MealChoice(parts);
      if (filters.allowsPrice(choice.total) &&
          filters.allowsNutrition(choice.facts)) {
        result.add(choice);
      }
    }
    return result;
  }

  MealResults search(
    Set<String> skip, {
    required int limit,
    bool Function(MealChoice)? accept,
  }) {
    final byRole = {for (final role in _roles) role: <CartItem>[]};
    for (final line in _eligible) {
      byRole[_courses[line.item.categoryId]]?.add(line);
    }
    final blocked = byRole.values.any((list) => list.isEmpty);
    var metadata = false, over = false, rejected = false, alreadyShown = false;
    if (blocked && filters.avoid.isNotEmpty) {
      final raw = const Preferences().matches(menu);
      final missing = _roles.where((r) => byRole[r]!.isEmpty);
      final exists = missing.every(
        (r) => raw.any((d) => _courses[d.categoryId] == r),
      );
      rejected = exists;
      metadata =
          exists &&
          raw.any(
            (dish) =>
                missing.contains(_courses[dish.categoryId]) &&
                (dish.nutrition.ingredients == null ||
                    dish.nutrition.allergens == null),
          );
    }

    final best = <MealChoice>[];
    int grade(MealChoice meal) =>
        (meal.matches(request) ? 0 : 2) +
        (request.spicy && !meal.chilli ? 1 : 0);
    int compare(MealChoice a, MealChoice b) {
      final rank = grade(a).compareTo(grade(b));
      if (rank != 0) return rank;
      if (Nutrition.metrics.contains(filters.sort)) {
        final left = a.facts[filters.sort], right = b.facts[filters.sort];
        if (left == null && right != null) return 1;
        if (left != null && right == null) return -1;
        if (left != null && right != null && left != right) {
          return const {'weight', 'protein'}.contains(filters.sort)
              ? right.compareTo(left)
              : left.compareTo(right);
        }
      }
      if (filters.sort == 'popular' &&
          a.parts.first.item.popular != b.parts.first.item.popular) {
        return a.parts.first.item.popular ? -1 : 1;
      }
      return a.total.compareTo(b.total);
    }

    void consider(List<CartItem> parts) {
      final meal = MealChoice(parts);
      if (accept != null && !accept(meal)) return;
      if (!filters.allowsPrice(meal.total)) {
        over = true;
        return;
      }
      if (!filters.allowsNutrition(meal.facts)) {
        metadata |= filters.limits.keys.any((k) => !meal.facts.containsKey(k));
        rejected = true;
        return;
      }
      if (skip.isNotEmpty && skip.contains(meal.key)) {
        alreadyShown = true;
        return;
      }
      if (best.length == limit && compare(meal, best.last) >= 0) return;
      final index = best.indexWhere((previous) => compare(meal, previous) < 0);
      best.insert(index < 0 ? best.length : index, meal);
      if (best.length > limit) best.removeLast();
    }

    // A category can supply many dishes. Keep only the best page and one
    // lookahead, never materialize the full cartesian product.
    if (!blocked) {
      for (final main in byRole[_Course.main]!) {
        for (final drink in byRole[_Course.drink] ?? const <CartItem?>[null]) {
          final subtotal = main.totalMinor + (drink?.totalMinor ?? 0);
          if (!filters.allowsPrice(subtotal)) {
            over = true;
            continue;
          }
          for (final side in byRole[_Course.side] ?? const <CartItem?>[null]) {
            consider([main, ?drink, ?side]);
          }
        }
      }
    }
    if (best.isNotEmpty) {
      // Offer substitutions only after the matching tier is exhausted.
      final top = best.takeWhile((m) => grade(m) == grade(best.first)).toList();
      return MealResults(top, hasAlternatives: top.length < best.length);
    }
    if (alreadyShown) return const MealResults([], issue: MealIssue.exhausted);
    final issue = metadata
        ? MealIssue.metadata
        : rejected
        ? MealIssue.restrictions
        : over
        ? MealIssue.budget
        : MealIssue.unavailable;
    // Offer clearly labelled mains only when a complete meal cannot fit.
    // Never substitute a partial meal for a dietary requirement.
    if (accept == null && filters.limits.isEmpty && filters.avoid.isEmpty) {
      for (final main in byRole[_Course.main]!) {
        consider([main]);
      }
    }
    return MealResults(best, issue: issue);
  }
}
