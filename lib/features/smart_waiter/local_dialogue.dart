import 'recommendations.dart';

// Match whole messages only. Do not silently consume extra food restrictions.
String normalized(String text) =>
    westernDigits(text)
        .toLowerCase()
        .replaceAll(RegExp(r"[’']"), '')
        .replaceAll(RegExp(r'[,،.!?؟۔]+$'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

// A dish name, price or a short "yes" can belong to several languages.
// Keep the current conversation language for ambiguous messages.
Language replyLanguage(String query, Language current) {
  if (RegExp(r'[ء-يٹپچڈڑژکگںھہیے]').hasMatch(query)) return Language.urdu;
  if (RegExp(
    r'\b(aap|apka|aapka|tum|kaun|kon|kia|kya|kese|kaise|kaisa|hai|hain|hy|ho|'
    r'mujhe|mujhay|mera|meri|chahiye|chahye|koi|kuch|aur|acha|achha|batao|bataen|'
    r'dikha\w*|dekhao|wala|wali|pehl[ai]|d(?:oo?|u)sr[ai]|teesra|chautha|'
    r'qeemat|keemat|kaunsa|konsa|iska|iski|isme|iss|kitne|btao|krdo|krna|'
    r'kitn[aiy]|karo|karein|karain|karna|khaun|khana|khanay|pasand|sasta|sasti|'
    r'ismein|iske|uska|uski|pehle|pehlay|badal|badlo|badlein|pichla|pichli|'
    r'rupay\w*|tak|zyada|zyaada|kam|halka|haan|shukri?ya|shukria|sala+m|ass?ala+m|murghi|machli|mashhoor)\b',
  ).hasMatch(query)) {
    return Language.roman;
  }
  if (RegExp(
    r'\b(i|my|you|me|show|suggest|what|who|how|which|where|recommend|another|'
    r'something|anything|please|thanks|want|would|under|below|within|cheaper|hello|this|its|replace|swap|does)\b',
  ).hasMatch(query)) {
    return Language.english;
  }
  return current;
}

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
    'suggest something else' ||
    'suggest something else please' ||
    'suggest another dish' ||
    'recommend something else' ||
    'show me something else' ||
    'not this one' ||
    'kuch aur suggest karo' ||
    'koi aur dikhao' ||
    'kuch aur dikhao' ||
    'کچھ اور دکھائیں' ||
    'anything else' ||
    'another option' ||
    'something else' ||
    'کچھ اور' ||
    'kuch aur' ||
    'koi aur' => 'alternative',
    'more' ||
    'show more' ||
    'discover more' ||
    'show me more' ||
    'مزید دکھائیں' ||
    'aur dikhao' ||
    'mazeed dikhao' => 'more',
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
    'iski qeemat' ||
    'iski qeemat kya hai' ||
    'iski calories kitni hain' ||
    'is ki price kya hai' ||
    'isme kitni calories hain' => 'details',
    _ => null,
  };
}

// Ordinals refer to the last offered group, never to a new menu sort.
int? localPosition(String query) {
  final word = query
      .replaceFirst(
        RegExp(
          r'^(?:please )?(?:show me |show |what about |tell me about |mujhe |mujhay |مجھے )?(?:the |number |option |#)?',
        ),
        '',
      )
      .replaceFirst(
        RegExp(
          r'(?: (?:one|dish|option|wala|wali|waala|waali|والا|والی))?(?: (?:dikhao|dekhao|dikhayein|dikha do|batao|دکھائیں|دکھاؤ))?(?: please)?$',
        ),
        '',
      );
  return switch (word) {
    '1' ||
    '1st' ||
    'first' ||
    'pehla' ||
    'pehli' ||
    'pahla' ||
    'پہلا' ||
    'پہلی' => 1,
    '2' ||
    '2nd' ||
    'second' ||
    'doosra' ||
    'dosra' ||
    'dusra' ||
    'doosri' ||
    'dusri' ||
    'دوسرا' ||
    'دوسری' => 2,
    '3' ||
    '3rd' ||
    'third' ||
    'teesra' ||
    'teesri' ||
    'tesra' ||
    'تیسرا' ||
    'تیسری' => 3,
    '4' ||
    '4th' ||
    'fourth' ||
    'chautha' ||
    'chotha' ||
    'chauthi' ||
    'چوتھا' ||
    'چوتھی' => 4,
    _ => null,
  };
}

// Offline and throttled clients retain a small deterministic menu vocabulary.
Map<String, dynamic> basicReply(String message) {
  final query = normalized(message);
  final filters = localRequest(query);
  if (filters != null) return {'intent': 'recommend', 'filters': filters};
  return {'intent': localIntent(query) ?? 'clarify'};
}
