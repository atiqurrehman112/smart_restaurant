import 'package:flutter/foundation.dart';

import '../../core/services/backend.dart';
import '../catalog/data/menu_repository.dart';
import '../catalog/models/menu_models.dart';
import '../catalog/widgets/money_input.dart';
import 'chat_context.dart';
import 'follow_up.dart';
import 'local_dialogue.dart';
import 'meal_request.dart';
import 'meals.dart';
import 'recommendations.dart';

part 'context_resolution.dart';

/// Store references, never a snapshot of prices or nutrition.
class WaiterTurn {
  WaiterTurn(
    this.message,
    this.intent,
    this.language, {
    this.question = '',
    this.notice = '',
    this.unranked,
    this.retrySeconds,
    this.picks = const [],
    this.preferences = const Preferences(),
    this.share = false,
    this.hasMore = false,
    this.ordinal = 0,
    this.meal,
    this.mealIssue,
    this.localSplit = false,
    this.followUp,
    this.focus,
    this.failure,
  });
  final FollowUp? followUp;
  final ChatFocus? focus;
  final String? failure;
  void Function(ChatFocus)? _onSelect;
  String? sizeId;
  void selectCard({String part = 'whole', String? size}) {
    sizeId = size;
    _onSelect?.call(ChatFocus(picks, selected, meal, part: part, sizeId: size));
  }

  final String message, intent, question, notice;
  final String? unranked;
  final int? retrySeconds;
  final Language language;
  final Preferences preferences;
  final List<String> picks;
  final bool share, hasMore;
  final int ordinal;
  final MealRequest? meal;
  final MealIssue? mealIssue;
  final bool localSplit;
  List<MealChoice> availableMeals(MenuCatalogue menu) =>
      meal == null || picks.isEmpty
      ? const []
      : MealPlanner(menu, meal!, preferences).resolve(picks);
  // Only a successful provider interpretation can become Groq history.
  String get source => share
      ? 'groq'
      : notice.isEmpty
      ? 'local'
      : 'fallback';
  int _selected = 0;
  final _viewed = <String>{};
  int get selected => _selected;
  set selected(int index) {
    _viewed.add(picks[index]);
    _selected = index;
    selectCard();
  }

  Iterable<String> get shown sync* {
    yield* picks.take(intent == 'compare' ? 2 : 1);
    yield* _viewed;
  }

  Map<String, String> context(Language current) => {
    'message': message,
    'intent': intent,
    if (question.isNotEmpty && language == current) 'question': question,
  };

  List<MenuItem> available(MenuCatalogue menu) {
    if (meal != null || picks.isEmpty) return const [];
    final live = {for (final item in preferences.matches(menu)) item.id: item};
    return [
      for (final id in picks)
        if (live.containsKey(id)) live[id]!,
    ];
  }
}

class WaiterConversation extends ChangeNotifier {
  final turns = <WaiterTurn>[];
  final _memory = ChatMemory();
  Language _language = Language.english;
  Language _reply = Language.english;
  Language get language => _language;
  set language(Language value) {
    _language = _reply = value;
  }

  final _rejected = <String>{};
  final _paged = <String>{};
  final _shown = <String>{};
  MealRequest? _meal;
  static const pageSize = 4;
  Preferences preferences = const Preferences();
  String draft = '';
  String? pending;
  bool get busy => pending != null;
  DateTime? _retryAt;
  String _limit = '';
  int _revision = 0;
  void clear({bool resetLanguage = false}) {
    _revision++;
    draft = '';
    pending = null;
    for (final turn in turns) {
      turn._onSelect = null;
    }
    turns.clear();
    _memory.clear();
    _rejected.clear();
    _paged.clear();
    _shown.clear();
    _meal = null;
    _reply = language;
    preferences = const Preferences();
    if (resetLanguage) {
      language = Language.english;
      _retryAt = null;
      _limit = '';
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _revision++;
    _memory.clear();
    for (final turn in turns) {
      turn._onSelect = null;
    }
    super.dispose();
  }

  void _append(WaiterTurn turn) {
    pending = null;
    turns.add(turn);
    if (turns.length > 24) turns.removeAt(0)._onSelect = null;
    if (turn.picks.isNotEmpty) {
      turn._onSelect = _memory.select;
      final focus = turn.focus;
      if (focus != null) {
        _memory.select(focus);
        turn.sizeId = focus.sizeId;
      } else {
        turn.selectCard();
      }
    }
    notifyListeners();
  }

  void custom(Preferences criteria, MenuCatalogue menu) {
    if (busy) return;
    _meal = null;
    _paged.clear();
    _shown.clear();
    preferences = criteria;
    final ids = _ranked(criteria, menu);
    _append(
      WaiterTurn(
        language.t('My preferences', 'میری پسند', 'Meri pasand'),
        'recommend',
        language,
        preferences: criteria,
        picks: ids.take(pageSize).toList(),
        hasMore: ids.length > pageSize,
      ),
    );
  }

  // Show category variety only in the default popularity view.
  List<String> _ranked(Preferences criteria, MenuCatalogue menu) {
    final matches = criteria
        .matches(menu)
        .where(
          (dish) => !_rejected.contains(dish.id) && !_paged.contains(dish.id),
        );
    if (criteria.sort != 'popular') {
      return matches.map((dish) => dish.id).toList();
    }
    final categories = <String>{};
    final first = <String>[], rest = <String>[];
    for (final dish in matches) {
      (categories.add(dish.categoryId) ? first : rest).add(dish.id);
    }
    return [...first, ...rest];
  }

  Future<void> ask(
    String value,
    MenuRepository repository,
    MenuCatalogue? Function() live,
  ) async {
    final message = value.trim();
    if (message.isEmpty || busy || message.length > 300) return;
    draft = '';
    final query = normalized(message);
    final lang = _reply = replyLanguage(query, _reply);
    final shortcut = localIntent(query);
    if (const {'identity', 'greet', 'welcome', 'thanks'}.contains(shortcut)) {
      _append(WaiterTurn(message, shortcut!, lang));
      return;
    }
    final current = live();
    if (current == null || current.fromCache) {
      _append(WaiterTurn(message, 'clarify', lang, notice: 'offline'));
      return;
    }
    final generation = ++_revision;
    final memory = _memory.snapshot();
    pending = message;
    notifyListeners();
    final last = turns.lastOrNull;
    final confirmsComparison =
        last != null &&
        last.question.isEmpty &&
        last.picks.length > 1 &&
        last.intent != 'compare' &&
        const {'yes', 'yes please', 'ہاں', 'جی', 'haan', 'ji'}.contains(query);
    final local = confirmsComparison ? 'compare' : shortcut;
    final ordinal = localPosition(query);
    final simple = localRequest(query);
    final parsedMeal = localMeal(
      query,
      followUp: _meal != null || preferences.term.isNotEmpty,
    );
    final changingParts =
        parsedMeal != null &&
        (_meal != null || preferences.term.isNotEmpty) &&
        RegExp(
          r'^(add |include |with |also |plus |aur |fries|a drink|drink|a side|side)',
        ).hasMatch(query);
    final remaining =
        ((_retryAt?.difference(DateTime.now()).inMilliseconds ?? 0) / 1000)
            .ceil();
    Map<String, dynamic> response;
    if (changingParts) {
      response = {'state': 'local', 'intent': 'recommend'};
    } else if (local != null) {
      response = {'state': 'local', 'intent': local};
    } else if (ordinal != null) {
      response = {'state': 'local', 'intent': 'details', 'position': ordinal};
    } else if (simple != null &&
        (simple.containsKey('sort') || simple.containsKey('budget'))) {
      // A plain ranking request must not acquire a model-inferred threshold.
      response = {'state': 'local', 'intent': 'recommend', 'filters': simple};
    } else if (remaining > 0) {
      response = {'state': _limit, 'retryAfterSeconds': remaining};
    } else {
      response = await _request(repository, message, lang, memory.hint);
      if (generation != _revision) return;
      final seconds = response['retryAfterSeconds'];
      if (seconds is int && seconds > 0 && seconds <= 86400) {
        _retryAt = DateTime.now().add(Duration(seconds: seconds));
        _limit = response['state'];
      }
    }
    final menu = live();
    final state = response['state'];
    // Keep resolution tied to what the customer saw when sending, even if
    // a refresh or a swipe occurs while the interpreter is responding.
    final directive = FollowUp.parse(response['followUp']);
    final fallback =
        memory.current == null ||
            (simple != null && simple['sort'] != 'price') ||
            (local != null && local != 'details')
        ? null
        : localFollowUp(query);
    final safe =
        !const {'denied', 'invalid', 'offline'}.contains(state) &&
        response['intent'] != 'boundary';
    final follow = directive ?? fallback;
    if (safe && follow != null && menu != null && !menu.fromCache) {
      final ai = state == 'ok' && directive != null;
      _respondToFocus(
        memory,
        follow,
        menu,
        message,
        lang,
        ordinal: ordinal ?? (response['position'] as int? ?? 0),
        share: ai,
        question: ai ? response['question'] as String? ?? '' : '',
        notice: ai || state == 'local'
            ? ''
            : state == 'ok'
            ? 'clarify'
            : state as String? ?? 'unavailable',
        retrySeconds: response['retryAfterSeconds'] as int?,
      );
      return;
    }
    final localClarification =
        state == 'ok' && response['intent'] == 'clarify' && simple != null;
    final ai = state == 'ok' && !localClarification;
    final retrySeconds = response['retryAfterSeconds'] as int?;
    final notice = localClarification
        ? 'clarify'
        : ai || state == 'local'
        ? ''
        : state as String? ?? 'unavailable';
    if (const {
      'limited',
      'unavailable',
      'app-limit',
      'app-day',
      'app-shared',
      'clarify',
    }.contains(notice)) {
      response = basicReply(message);
    }
    final modelMeal = response['meal'];
    final canSplit =
        parsedMeal != null &&
        !const {'denied', 'invalid', 'offline'}.contains(notice) &&
        const {
          'recommend',
          'clarify',
          'alternative',
        }.contains(response['intent']);
    final split = canSplit && modelMeal == null;
    if (split && response['intent'] == 'clarify') {
      response = {'intent': 'recommend'};
    }
    final position = response['position'] as int? ?? 0;
    final intent = position > 0
        ? 'details'
        : response['intent'] as String? ?? 'clarify';
    final question = split ? '' : response['question'] as String? ?? '';
    if (!const {
          'recommend',
          'details',
          'compare',
          'alternative',
          'more',
        }.contains(intent) ||
        menu == null ||
        menu.fromCache) {
      _append(
        WaiterTurn(
          message,
          intent,
          lang,
          notice: menu == null || menu.fromCache ? 'offline' : notice,
          retrySeconds: retrySeconds,
          question: question,
          share: ai,
        ),
      );
      return;
    }
    final filters = Map<String, dynamic>.from(
      response['filters'] as Map? ?? {},
    );
    MealRequest? meal;
    if (changingParts) {
      meal = (_meal ?? MealRequest(main: preferences.term)).withParts(
        parsedMeal.request,
      );
    } else if (canSplit) {
      // A complete phrase fixes the courses even if a model compresses
      // them into one term. Keep all validated filters and exclusions.
      meal = parsedMeal.request;
    } else if (modelMeal is Map) {
      meal = MealRequest.fromMap(modelMeal);
    } else if (_meal != null &&
        (intent != 'recommend' ||
            filters.isNotEmpty && !filters.containsKey('term'))) {
      meal = _meal;
    }
    if (meal != null) {
      filters.remove('term');
      if (canSplit && parsedMeal.budget != null) {
        filters['budget'] = parsedMeal.budget;
      }
    }
    if (const {
      'food',
      'something',
      'meal',
      'dish',
      'menu',
      'anything',
    }.contains((filters['term'] as String?)?.toLowerCase())) {
      filters.remove('term');
    }
    final remove = List<String>.from(response['remove'] as List? ?? []);
    final unchanged = filters.isEmpty && remove.isEmpty;
    final next = refine(preferences, filters, [
      ...remove,
      if (meal != null) 'term',
    ]);
    final prior = turns.reversed.where((t) => t.picks.isNotEmpty).firstOrNull;
    final group = turns.reversed
        .where(
          (t) => const {'recommend', 'alternative', 'more'}.contains(t.intent),
        )
        .firstOrNull;
    if (prior != null) _shown.addAll(prior.shown);
    if (intent == 'alternative') {
      _rejected.addAll(_shown);
    } else if (intent == 'more' && group != null) {
      _paged.addAll(group.picks);
    } else if (intent == 'recommend') {
      _paged.clear();
      _shown.clear();
    }
    final reference =
        position > 0 ||
        unchanged && const {'compare', 'details'}.contains(intent);
    if (reference && memory.current != null) {
      meal = memory.current!.meal;
    }
    _meal = meal;
    var display = next;
    final planner = meal == null ? null : MealPlanner(menu, meal, next);
    final original = memory.current?.keys ?? group?.picks ?? const <String>[];
    final plan = planner == null
        ? null
        : reference
        ? MealResults(planner.resolve(original))
        : planner.search({..._rejected, ..._paged}, limit: pageSize + 1);
    var ids =
        plan?.options.map((choice) => choice.key).toList() ??
        _ranked(next, menu);
    // A ranking is optional. A requested numeric bound, ingredient exclusion,
    // budget, availability check or restaurant boundary is never optional.
    if (meal == null &&
        ids.isEmpty &&
        Nutrition.metrics.contains(next.sort) &&
        next.matches(menu).isEmpty) {
      display = refine(next, {}, ['sort']);
      ids = _ranked(display, menu);
    }
    if (position > 0) {
      final ref = original.elementAtOrNull(position - 1);
      ids = ref != null && ids.contains(ref) ? [ref] : [];
    } else if (intent == 'compare' && unchanged) {
      ids = original.take(2).where(ids.contains).toList();
    } else if (intent == 'details' && unchanged) {
      final ref = memory.current?.key;
      ids = ids.where((id) => id == ref).toList();
    }
    preferences = next;
    _append(
      WaiterTurn(
        message,
        intent,
        lang,
        notice: notice,
        question: question,
        share: ai,
        retrySeconds: retrySeconds,
        unranked: next.sort == display.sort ? null : next.sort,
        preferences: display,
        ordinal: position,
        focus: reference && ids.isNotEmpty
            ? ChatFocus(original, original.indexOf(ids.first), meal)
            : null,
        meal: meal,
        mealIssue: plan?.issue,
        localSplit: split && ai,
        picks: ids.take(pageSize).toList(),
        hasMore: ids.length > pageSize || plan?.hasAlternatives == true,
      ),
    );
  }

  Future<Map<String, dynamic>> _request(
    MenuRepository repository,
    String message,
    Language lang,
    Map<String, dynamic>? focus,
  ) async {
    try {
      final history = turns.reversed
          .where((t) => t.share)
          .take(3)
          .toList()
          .reversed;
      return repository is WaiterMenu
          ? await (repository as WaiterMenu).interpret(
              message,
              language: lang.name,
              focus: focus,
              turns: [for (final t in history) t.context(lang)],
            )
          : {'state': 'unavailable'};
    } on BackendFailure catch (e) {
      final details = e.details;
      final reason = details is Map ? details['reason'] : null;
      return {
        if (details is Map && details['retryAfterSeconds'] is int)
          'retryAfterSeconds': details['retryAfterSeconds'],
        'state': switch (e.code) {
          'resource-exhausted' => switch (reason) {
            'user-day' || 'global-day' => 'app-day',
            'global-minute' => 'app-shared',
            _ => 'app-limit',
          },
          'unauthenticated' || 'permission-denied' => 'denied',
          'invalid-argument' => 'invalid',
          _ => 'unavailable',
        },
      };
    } catch (_) {
      return {'state': 'unavailable'};
    }
  }
}

Preferences refine(
  Preferences old,
  Map<String, dynamic> changes,
  List<String> remove,
) {
  final avoid = {
    for (final part in [old.avoid, changes['avoid'] ?? ''])
      for (final word in (part as String).split(','))
        if (word.trim().isNotEmpty) word.trim(),
  };
  return Preferences(
    avoid: avoid.join(', '),
    budget: changes['budget'] != null
        ? parsePaisa(changes['budget'].toString())
        : remove.contains('budget')
        ? null
        : old.budget,
    term: changes['term'] ?? (remove.contains('term') ? '' : old.term),
    sort: changes['sort'] ?? (remove.contains('sort') ? 'popular' : old.sort),
    limits: {
      for (final key in Nutrition.metrics)
        if (changes[key] != null)
          key: changes[key] as num
        else if (!remove.contains(key) && old.limits.containsKey(key))
          key: old.limits[key]!,
    },
  );
}
