import 'package:flutter/foundation.dart';

import '../../core/services/backend.dart';
import '../catalog/data/menu_repository.dart';
import '../catalog/models/menu_models.dart';
import '../catalog/widgets/money_input.dart';
import 'recommendations.dart';

/// Store references, never a snapshot of prices or nutrition.
class WaiterTurn {
  WaiterTurn(
    this.message,
    this.intent,
    this.language, {
    this.question = '',
    this.notice = '',
    this.picks = const [],
    this.preferences = const Preferences(),
    this.share = false,
  });
  final String message, intent, question, notice;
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
  int _revision = 0;
  void clear({bool resetLanguage = false}) {
    _revision++;
    draft = '';
    pending = null;
    turns.clear();
    preferences = const Preferences();
    if (resetLanguage) language = Language.english;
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
    final current = live();
    if (current == null || current.fromCache) {
      _append(WaiterTurn(message, 'clarify', language, notice: 'offline'));
      return;
    }
    final generation = ++_revision;
    pending = message;
    final lang = language;
    notifyListeners();
    Map<String, dynamic> response;
    try {
      final history = turns.reversed
          .where((t) => t.share)
          .take(3)
          .toList()
          .reversed;
      response = repository is WaiterMenu
          ? await (repository as WaiterMenu).interpret(
              message,
              language: lang.name,
              turns: [for (final t in history) t.context(lang)],
            )
          : {'state': 'unavailable'};
    } on BackendFailure catch (e) {
      response = {
        'state': switch (e.code) {
          'resource-exhausted' => 'limited',
          'unauthenticated' || 'permission-denied' => 'denied',
          'invalid-argument' => 'invalid',
          _ => 'unavailable',
        },
      };
    } catch (_) {
      response = {'state': 'unavailable'};
    }
    if (generation != _revision) return;
    final menu = live();
    final state = response['state'];
    final ai = state == 'ok';
    if (!ai && (state == 'limited' || state == 'unavailable')) {
      response = basicReply(message);
    }
    final last = turns.lastOrNull;
    final confirmsComparison =
        last != null &&
        last.question.isEmpty &&
        last.picks.length > 1 &&
        last.intent != 'compare' &&
        const {
          'yes',
          'yes please',
          'ہاں',
          'جی',
          'haan',
          'ji',
        }.contains(message.toLowerCase()) &&
        (ai || state == 'unavailable' || state == 'limited');
    final intent = confirmsComparison
        ? 'compare'
        : response['intent'] as String? ?? 'clarify';
    final notice = ai ? '' : state as String? ?? 'unavailable';
    final question = confirmsComparison
        ? ''
        : response['question'] as String? ?? '';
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
          question: question,
          share: ai,
        ),
      );
      return;
    }
    if (confirmsComparison) response = {};
    final filters = Map<String, dynamic>.from(
      response['filters'] as Map? ?? {},
    );
    final remove = List<String>.from(response['remove'] as List? ?? []);
    final next = refine(preferences, filters, remove);
    final prior = turns.reversed
        .where((turn) => turn.picks.isNotEmpty)
        .firstOrNull;
    final position = response['position'] as int? ?? 0;
    var ids = next.matches(menu).map((dish) => dish.id).toList();
    if (position > 0) {
      // Never silently substitute another item for a referenced dish.
      final ref = prior?.picks.elementAtOrNull(position - 1);
      ids = ref != null && ids.contains(ref) ? [ref] : [];
    } else if (intent == 'alternative' && prior != null) {
      ids.removeWhere(prior.picks.take(prior.selected + 1).contains);
    } else if (intent == 'compare' &&
        prior != null &&
        filters.isEmpty &&
        remove.isEmpty) {
      ids = prior.picks.take(2).where(ids.contains).toList();
    } else if (intent == 'details' &&
        prior != null &&
        filters.isEmpty &&
        remove.isEmpty) {
      final ref = prior.picks[prior.selected];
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
        preferences: next,
        picks: ids,
      ),
    );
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

// Deliberately limited fallback. Unrecognized requests must not drop restrictions.
Map<String, dynamic> basicReply(String message) {
  final query = message.toLowerCase().trim().replaceFirst(
    RegExp('[?؟!]+\$'),
    '',
  );
  final filters = localRequest(query);
  if (filters != null) return {'intent': 'recommend', 'filters': filters};
  return {
    'intent': switch (query) {
      'hi' || 'hello' || 'salam' || 'سلام' => 'greet',
      'thanks' || 'thank you' || 'shukriya' || 'شکریہ' => 'thanks',
      'popular' ||
      'popular dishes' ||
      'مقبول کھانے' ||
      'mashhoor khanay' => 'recommend',
      'compare' || 'compare them' || 'موازنہ' || 'muqabla' => 'compare',
      'another' || 'another option' || 'کچھ اور' || 'kuch aur' => 'alternative',
      'details' || 'تفصیل' || 'tafseel' => 'details',
      _ => 'clarify',
    },
  };
}
