import 'package:flutter/foundation.dart';

import '../../core/services/backend.dart';
import '../catalog/data/menu_repository.dart';
import '../catalog/models/menu_models.dart';
import '../catalog/widgets/money_input.dart';
import 'local_dialogue.dart';
import 'recommendations.dart';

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
  });
  final String message, intent, question, notice;
  final String? unranked;
  final int? retrySeconds;
  final Language language;
  final Preferences preferences;
  final List<String> picks;
  final bool share;
  int selected = 0;

  Map<String, String> context(Language current) => {
    'message': message,
    'intent': intent,
    if (question.isNotEmpty && language == current) 'question': question,
  };

  List<MenuItem> available(MenuCatalogue menu) {
    if (picks.isEmpty) return const [];
    final live = {for (final item in preferences.matches(menu)) item.id: item};
    return [
      for (final id in picks)
        if (live.containsKey(id)) live[id]!,
    ];
  }
}

class WaiterConversation extends ChangeNotifier {
  final turns = <WaiterTurn>[];
  Language language = Language.english;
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
    turns.clear();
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
    super.dispose();
  }

  void _append(WaiterTurn turn) {
    pending = null;
    turns.add(turn);
    if (turns.length > 24) turns.removeAt(0);
    notifyListeners();
  }

  void custom(Preferences criteria, MenuCatalogue menu) {
    if (busy) return;
    preferences = criteria;
    _append(
      WaiterTurn(
        language.t('My preferences', 'میری پسند', 'Meri pasand'),
        'recommend',
        language,
        preferences: criteria,
        picks: criteria.matches(menu).map((dish) => dish.id).toList(),
      ),
    );
  }

  Future<void> ask(
    String value,
    MenuRepository repository,
    MenuCatalogue? Function() live,
  ) async {
    final message = value.trim();
    if (message.isEmpty || busy || message.length > 300) return;
    draft = '';
    final lang = language;
    final query = normalized(message);
    final shortcut = localIntent(query);
    if (const {'identity', 'greet', 'welcome', 'thanks'}.contains(shortcut)) {
      _append(WaiterTurn(message, shortcut!, lang));
      return;
    }
    final current = live();
    if (current == null || current.fromCache) {
      _append(WaiterTurn(message, 'clarify', language, notice: 'offline'));
      return;
    }
    final generation = ++_revision;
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
    final remaining =
        ((_retryAt?.difference(DateTime.now()).inMilliseconds ?? 0) / 1000)
            .ceil();
    Map<String, dynamic> response;
    if (local != null) {
      response = {'state': 'local', 'intent': local};
    } else if (ordinal != null && last != null) {
      response = {'state': 'local', 'intent': 'details', 'position': ordinal};
    } else if (simple?.containsKey('sort') == true && remaining <= 0) {
      // A plain ranking request must not acquire a model-inferred threshold.
      response = {'state': 'local', 'intent': 'recommend', 'filters': simple};
    } else if (remaining > 0) {
      response = {'state': _limit, 'retryAfterSeconds': remaining};
    } else {
      response = await _request(repository, message, lang);
      if (generation != _revision) return;
      final seconds = response['retryAfterSeconds'];
      if (seconds is int && seconds > 0 && seconds <= 86400) {
        _retryAt = DateTime.now().add(Duration(seconds: seconds));
        _limit = response['state'];
      }
    }
    final menu = live();
    final state = response['state'];
    final ai = state == 'ok';
    final retrySeconds = response['retryAfterSeconds'] as int?;
    final notice = ai || state == 'local'
        ? ''
        : state as String? ?? 'unavailable';
    if (const {
      'limited',
      'unavailable',
      'app-limit',
      'app-day',
      'app-shared',
      'clarify',
    }.contains(state)) {
      response = basicReply(message);
    } else if (ai && response['intent'] == 'clarify' && simple != null) {
      response = basicReply(message);
    }
    final intent = response['intent'] as String? ?? 'clarify';
    final question = response['question'] as String? ?? '';
    if (!const {
          'recommend',
          'details',
          'compare',
          'alternative',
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
    final next = refine(preferences, filters, remove);
    final prior = turns.reversed.where((t) => t.picks.isNotEmpty).firstOrNull;
    final position = response['position'] as int? ?? 0;
    var display = next;
    var items = next.matches(menu);
    // A ranking is optional. A requested numeric bound, ingredient exclusion,
    // budget, availability check or restaurant boundary is never optional.
    if (items.isEmpty && Nutrition.metrics.contains(next.sort)) {
      display = refine(next, {}, ['sort']);
      items = display.matches(menu);
    }
    var ids = items.map((dish) => dish.id).toList();
    if (position > 0) {
      final ref = prior?.picks.elementAtOrNull(position - 1);
      ids = ref != null && ids.contains(ref) ? [ref] : [];
    } else if (intent == 'alternative' && prior != null) {
      ids.removeWhere(prior.picks.take(prior.selected + 1).contains);
    } else if (intent == 'compare' &&
        prior != null &&
        filters.isEmpty &&
        remove.isEmpty) {
      ids = prior.picks.take(2).where(ids.contains).toList();
    } else if (intent == 'details' && filters.isEmpty && remove.isEmpty) {
      final ref = prior == null ? null : prior.picks[prior.selected];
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
        picks: ids,
      ),
    );
  }

  Future<Map<String, dynamic>> _request(
    MenuRepository repository,
    String message,
    Language lang,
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
