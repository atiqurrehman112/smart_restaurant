import 'recommendations.dart';

// Match whole messages only. Do not silently consume extra food restrictions.
String normalized(String text) =>
    westernDigits(text)
        .toLowerCase()
        .replaceAll(RegExp(r"[’']"), '')
        .replaceAll(RegExp(r'[,،.!?؟۔]+$'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

String? localIntent(String query) {
  if (RegExp(
    r'^(?:hi|hello|hey|salam|salaam|ass?ala+m ?(?:o|u)? ?al[ae]i?kum|سلام|السلام علیکم)(?:[ ,]+(?:there|waiter|ji|bhai))?$',
  ).hasMatch(query)) {
    return 'greet';
  }
  if (RegExp(
    r'^(?:(?:hi|hey|hello|salaam|salam)[, ]+)?(?:who are you|what(?:s| is) your name|what can you do|are you (?:a bot|an ai|human|a real waiter)|(?:aap|ap|tum) (?:k[oau]+n|kya|kia) (?:ho|hain|hen|hai)|(?:(?:aap|ap) (?:ka)|tumhara|apka|aapka) na+m (?:kia|kya) (?:hai|he|hy)|آپ کون ہیں|آپ کا نام کیا ہے)$',
  ).hasMatch(query)) {
    return 'identity';
  }
  return switch (query) {
    'how are you' ||
    'hello how are you' ||
    'kaise ho' ||
    'kese ho' ||
    'kya haal hai' ||
    'kia hal hai' ||
    'کیسے ہیں' => 'welcome',
    'thanks' || 'thank you' || 'shukria' || 'shukriya' || 'شکریہ' => 'thanks',
    'popular' ||
    'popular dishes' ||
    'what do you recommend' ||
    'suggest something' ||
    'recommend something' ||
    'im hungry' ||
    'show me the menu' ||
    'مقبول کھانے' ||
    'کچھ اچھا بتائیں' ||
    'mashhoor khanay' ||
    'kuch acha batao' ||
    'kuch achha batao' ||
    'kuch acha suggest karo' ||
    'mujhe bhook lagi hai' ||
    'kuch acha recommend karo' ||
    'kuch bhi' ||
    'kya recommend karte ho' ||
    'menu dikhao' ||
    'what should i eat' ||
    'suggest me something' ||
    'recommend some food' ||
    'what is good today' => 'recommend',
    'compare' ||
    'compare them' ||
    'compare both' ||
    'dono ka muqabla karo' ||
    'dono compare karo' ||
    'موازنہ' ||
    'muqabla' => 'compare',
    'another' ||
    'anything else' ||
    'another option' ||
    'something else' ||
    'کچھ اور' ||
    'kuch aur' ||
    'koi aur' ||
    'aur dikhao' => 'alternative',
    'details' ||
    'how much is it' ||
    'what about this one' ||
    'its price' ||
    'nutrition' ||
    'calories' ||
    'protein' ||
    'تفصیل' ||
    'tafseel' ||
    'iski price kya hai' ||
    'is ki price kya hai' ||
    'isme kitni calories hain' => 'details',
    _ => null,
  };
}

int? localPosition(String query) => switch (query) {
  'pehla wala' || 'pehli wali' || 'پہلا والا' => 1,
  'doosra wala' || 'dusra wala' || 'doosri wali' || 'دوسرا والا' => 2,
  'teesra wala' || 'تیسرا والا' => 3,
  _ => null,
};

// Offline and throttled clients retain a small deterministic menu vocabulary.
Map<String, dynamic> basicReply(String message) {
  final query = normalized(message);
  final filters = localRequest(query);
  if (filters != null) return {'intent': 'recommend', 'filters': filters};
  return {'intent': localIntent(query) ?? 'clarify'};
}
