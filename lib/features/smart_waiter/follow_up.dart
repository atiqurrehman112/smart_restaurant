import '../catalog/models/menu_models.dart';
import 'chat_context.dart';

/// Small offline grammar. Compose an operation, topic, course and reference
/// rather than matching complete sentences. Unknown words, quantities or
/// multiple intents must go through the interpreter or get clarification.
const _concepts = {
  'protein': 'protein proteins پروٹین',
  'calories': 'calorie calories kcal کیلوریز کیلوری',
  'fat': 'fat fats charbi چکنائی',
  'carbs': 'carbs carbohydrates کاربوہائیڈریٹ',
  'weight': 'weight wazan وزن',
  'price': 'price cost qeemat keemat قیمت',
  'drink': 'drink beverage drinks مشروب ڈرنک',
  'side': 'side starter سائیڈ',
  'main': 'entree main dish ڈش',
  'whole': 'meal combo total combined together کھانا',
  'cheaper': 'cheaper inexpensive affordable sasta sasti سستا سستی',
  'replace':
      'replace change swap switch badal badlo badlein badalna بدل تبدیل بدلیں',
  'recall': 'suggested recommended showed mentioned remind recall again pehle pehlay bataya dikhaya پہلے بتایا تجویز',
  'previous': 'previous earlier pichla pichli پچھلا پچھلی',
  'reference': 'it its this that these those same iska iski iske isme ismein iss yeh ye uski uska woh wo یہ اس اسکی اسے وہ',
  'question': 'is are does has whats what how about much many tell check kya kitna kitni kitne batao btao کیا کتنی کتنا بتائیں',
};
final _lexicon = {
  for (final entry in _concepts.entries)
    for (final word in entry.value.split(' ')) word: entry.key,
};
final _filler =
    ('a the for you your can could would please i me my show one option to and of in '
            'before had have do did contain contains there make get something want with instead high lots very any was sufficient enough '
            'aap ap ne mujhe mujhay ko wala wali jo tha thi ka ki ke hai hain hy he do dein karo kar kr krdo '
            'mein mai zyada bohat aur kuch thora kiya suggest '
            'مجھے آپ نے میں کا کی کے والا والی ہے ہیں تھا تھی دیا زیادہ کتنے دیں کر دو کریں')
        .split(' ')
        .toSet();

// One edit or adjacent transposition, on longer words only. Never correct
// amounts, menu identifiers, unknown restrictions or ambiguous concepts.
bool _near(String a, String b) {
  if ((a.length - b.length).abs() > 1 || a.length < 4 || b.length < 4) {
    return false;
  }
  if (a.length > b.length) return _near(b, a);
  var i = 0;
  while (i < a.length && a[i] == b[i]) {
    i++;
  }
  if (a.length != b.length) {
    return a.length >= 5 && a.substring(i) == b.substring(i + 1);
  }
  if (i == a.length) return true;
  return a.length >= 5 && a.substring(i + 1) == b.substring(i + 1) ||
      i + 1 < a.length &&
          a[i] == b[i + 1] &&
          a[i + 1] == b[i] &&
          a.substring(i + 2) == b.substring(i + 2);
}

FollowUp? localFollowUp(String query) {
  final slots = <String>{};
  for (final word in query.split(' ')) {
    if (_filler.contains(word)) continue;
    var concept = _lexicon[word];
    if (concept == null) {
      if (!RegExp(r'^[a-z]{4,16}$').hasMatch(word)) return null;
      final possible = {
        for (final e in _lexicon.entries)
          if (_near(word, e.key)) e.value,
      };
      if (possible.length != 1) return null;
      concept = possible.single;
    }
    slots.add(concept);
  }
  final metrics = slots.intersection({...Nutrition.metrics, 'price'});
  final courses = slots.intersection({'drink', 'side', 'main', 'whole'});
  if (metrics.length > 1 || courses.length > 1) return null;
  final part = courses.firstOrNull;
  final previous = slots.contains('previous');
  if (slots.contains('replace')) {
    if (part == null ||
        part == 'whole' ||
        metrics.isNotEmpty ||
        slots.contains('cheaper')) {
      return null;
    }
    return FollowUp('replace', part: part, previous: previous);
  }
  if (slots.contains('cheaper') && metrics.isEmpty) {
    return FollowUp('cheaper', part: part, previous: previous);
  }
  if (metrics.isEmpty &&
      query.startsWith('how much ') &&
      (slots.contains('reference') || part != null)) {
    metrics.add('price');
  }
  if (metrics.isNotEmpty && (slots.length > 1 || query == metrics.single)) {
    return FollowUp(
      'inspect',
      metric: metrics.single,
      part: part,
      previous: previous,
    );
  }
  if (slots.contains('recall') || previous) {
    return FollowUp('recall', previous: previous);
  }
  return null;
}
