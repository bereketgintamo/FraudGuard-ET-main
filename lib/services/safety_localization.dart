import '../l10n.dart';

class SafetyLanguage {
  final String code;
  final String label;
  final String speechLocale;

  const SafetyLanguage(this.code, this.label, this.speechLocale);
}

class SafetyLocalization {
  static const languages = [
    SafetyLanguage('en', 'English', 'en-US'),
    SafetyLanguage('am', 'አማርኛ', 'am-ET'),
    SafetyLanguage('om', 'Afaan Oromoo', 'om-ET'),
    SafetyLanguage('ti', 'ትግርኛ', 'ti-ET'),
    SafetyLanguage('so', 'Soomaali', 'so-SO'),
  ];

  static String? _selectedLanguage;

  static String get languageCode =>
      _selectedLanguage ?? (L.lang == 'am' ? 'am' : 'en');

  static set languageCode(String value) {
    if (!languages.any((language) => language.code == value)) {
      throw ArgumentError.value(value, 'value', 'Unsupported safety language');
    }
    _selectedLanguage = value;
  }

  static SafetyLanguage get currentLanguage =>
      languages.firstWhere((language) => language.code == languageCode);

  static const _text = <String, Map<String, String>>{
    'en': {
      'language': 'Safety language',
      'safe': 'No obvious red flags',
      'suspicious': 'Suspicious',
      'scam': 'Likely scam',
      'risk': 'Risk score',
      'low': 'Low',
      'medium': 'Medium',
      'high': 'High',
      'reasons': 'Why this was flagged',
      'message_analyzer': 'Message analyzer',
      'ai_voice_assistant': 'AI voice assistant',
      'ask_fraud_safety': 'Ask about fraud safety...',
      'paste_msg': 'Paste a message to check',
      'check': 'Analyze message',
      'thinking': 'Thinking...',
      'ask_fraudguard_ai': 'Ask FraudGuard AI',
      'ai_response': 'AI response',
      'speak_warning': 'Speak warning',
      'speech_input_unavailable':
          'Speech recognition is not available for this language on this device.',
      'speech_output_unavailable':
          'A speech voice for this language is not installed on this device.',
      'sender_identity_caution':
          'A sender name shown in an SMS does not prove who sent it. Confirm payments in the official provider app.',
      'warning_voice':
          'Warning. This message has potential scam signs. Do not share your PIN or one-time code. Verify through the official provider.',
      'reason_prize': 'Prize or lottery bait',
      'reason_suspension': 'Threatens account suspension',
      'reason_verify': 'Asks you to verify your account',
      'reason_secrets': 'Asks for a PIN, password, or one-time code',
      'reason_urgency': 'Creates false urgency',
      'reason_return': 'Wrong-transfer or refund pressure',
      'reason_link': 'Contains a link',
      'reason_short_link': 'Uses a shortened link',
      'reason_insecure_link': 'Link does not use HTTPS',
      'reason_ip_link': 'Link points directly to an IP address',
      'reason_credentials_link': 'Link contains hidden login credentials',
      'reason_risky_domain': 'Link uses a potentially risky domain ending',
      'reason_guaranteed_returns':
          'Promises guaranteed or unusually high investment returns',
      'reason_advance_fee':
          'Requests an upfront fee to release money, a loan, or a prize',
      'reason_remote_access':
          'Asks you to install remote-access or screen-sharing software',
      'reason_payment_return':
          'Claims a payment was sent by mistake and asks for money back',
      'reason_no_scam_phrases':
          'No obvious scam phrases found; verify payments in the official app.',
      'cached_indicator_match': 'Matches a reviewed community fraud indicator.',
    },
    'am': {
      'language': 'የደህንነት ቋንቋ',
      'safe': 'ግልጽ የአደጋ ምልክት አልታየም',
      'suspicious': 'አጠራጣሪ',
      'scam': 'ማጭበርበር ሊሆን ይችላል',
      'risk': 'የስጋት ነጥብ',
      'low': 'ዝቅተኛ',
      'medium': 'መካከለኛ',
      'high': 'ከፍተኛ',
      'reasons': 'የተገኙ ምልክቶች',
      'message_analyzer': 'የመልዕክት ተንታኝ',
      'ai_voice_assistant': 'የAI ድምፅ ረዳት',
      'ask_fraud_safety': 'ስለ ማጭበርበር ደህንነት ይጠይቁ...',
      'paste_msg': 'ለመመርመር መልዕክት ይለጥፉ',
      'check': 'መልዕክት መርምር',
      'thinking': 'በማሰብ ላይ...',
      'ask_fraudguard_ai': 'FraudGuard AIን ይጠይቁ',
      'ai_response': 'የAI ምላሽ',
      'speak_warning': 'ማስጠንቀቂያውን አንብብ',
      'speech_input_unavailable': 'በዚህ መሣሪያ ይህን ቋንቋ በድምፅ መለየት አይቻልም።',
      'speech_output_unavailable': 'በዚህ መሣሪያ የዚህ ቋንቋ ድምፅ አልተጫነም።',
      'sender_identity_caution':
          'በSMS ላይ የሚታየው የላኪ ስም መልዕክቱን ማን እንደላከ አያረጋግጥም። ክፍያን በአቅራቢው ይፋዊ መተግበሪያ ያረጋግጡ።',
      'warning_voice':
          'ማስጠንቀቂያ። ይህ መልዕክት የማጭበርበር ምልክቶች አሉት። ፒን ወይም አንድ ጊዜ የሚጠቀሙበትን ኮድ አያጋሩ። በይፋዊ አቅራቢ ያረጋግጡ።',
      'reason_prize': 'የሽልማት ወይም ሎተሪ ማታለያ',
      'reason_suspension': 'አካውንትዎ እንደሚታገድ ያስፈራራል',
      'reason_verify': 'አካውንትዎን እንዲያረጋግጡ ይጠይቃል',
      'reason_secrets': 'ፒን፣ የይለፍ ቃል ወይም ኦቲፒ ይጠይቃል',
      'reason_urgency': 'የሐሰት ጥድፊያ ይፈጥራል',
      'reason_return': 'የተሳሳተ ዝውውር ወይም ገንዘብ መመለስ ጫና',
      'reason_link': 'ሊንክ ይዟል',
      'reason_short_link': 'የተደበቀ አጭር ሊንክ ይጠቀማል',
      'reason_insecure_link': 'ሊንኩ HTTPS አይጠቀምም',
      'reason_ip_link': 'ሊንኩ በቀጥታ ወደ IP አድራሻ ይሄዳል',
      'reason_credentials_link': 'ሊንኩ የተደበቁ የመግቢያ መረጃዎችን ይዟል',
      'reason_risky_domain': 'ሊንኩ አደገኛ ሊሆን የሚችል የድረ-ገጽ መጨረሻ ይጠቀማል',
      'reason_guaranteed_returns': 'እርግጠኛ ወይም ከመጠን በላይ ትርፍ ቃል ይገባል',
      'reason_advance_fee': 'ገንዘብ፣ ብድር ወይም ሽልማት ለመልቀቅ ቅድሚያ ክፍያ ይጠይቃል',
      'reason_remote_access': 'የርቀት መቆጣጠሪያ መተግበሪያ እንዲጭኑ ይጠይቃል',
      'reason_payment_return': 'ክፍያ በስህተት እንደተላከ በመናገር ገንዘብ እንዲመልሱ ይጠይቃል',
      'reason_no_scam_phrases': 'ግልጽ የማጭበርበር ሐረግ አልተገኘም፤ በይፋዊ መተግበሪያ ያረጋግጡ።',
      'cached_indicator_match': 'ከተገመገመ የማህበረሰብ የማጭበርበር ምልክት ጋር ተዛምዷል።',
    },
    'om': {
      'language': 'Afaan nageenyaa',
      'safe': 'Mallattoon balaa ifaa hin argamne',
      'suspicious': 'Shakkisiisaa',
      'scam': 'Gowwoomsaa taʼuu dandaʼa',
      'risk': 'Sadarkaa balaa',
      'low': 'Gadi aanaa',
      'medium': 'Giddugaleessa',
      'high': 'Olaanaa',
      'reasons': 'Maaliif akeekkachiifame',
      'message_analyzer': 'Xiinxala ergaa',
      'ai_voice_assistant': 'Gargaaraa sagalee AI',
      'ask_fraud_safety': 'Nageenya gowwoomsaa gaafadhu...',
      'paste_msg': 'Ergaa qorachuuf asitti maxxansi',
      'check': 'Ergaa xiinxali',
      'thinking': 'Yaadaa jira...',
      'ask_fraudguard_ai': 'FraudGuard AI gaafadhu',
      'ai_response': 'Deebii AI',
      'speak_warning': 'Akeekkachiisa dubbisi',
      'speech_input_unavailable':
          'Meeshaan kun afaan kanaan dubbii adda baasuu hin dandaʼu.',
      'speech_output_unavailable':
          'Sagaleen afaan kanaa meeshaa kana irratti hin jiru.',
      'sender_identity_caution':
          'Maqaan ergaa SMS irratti mulʼatu eenyu akka erge hin mirkaneessu. Kaffaltii appii ofiisaa keessatti mirkaneessi.',
      'warning_voice':
          'Akeekkachiisa. Ergaan kun mallattoolee gowwoomsaa qabaachuu dandaʼa. PIN ykn koodii yeroo tokkoo hin kennin. Appii kaffaltii ofiisaa keessatti mirkaneessi.',
      'reason_prize': 'Gowwoomsaa badhaasaa ykn lotorii',
      'reason_suspension': 'Akkaawuntiin ni cufama jedhee doorsisa',
      'reason_verify': 'Akkaawuntii kee akka mirkaneessitu gaafata',
      'reason_secrets': 'PIN, jecha icciitii ykn koodii yeroo tokkoo gaafata',
      'reason_urgency': 'Ariifachiisummaa sobaa uuma',
      'reason_return': 'Gowwoomsaa kaffaltii dogoggoraan deebiʼuu',
      'reason_link': 'Liinkii qaba',
      'reason_short_link': 'Liinkii gabaabaa fayyadama',
      'reason_insecure_link': 'Liinkiin HTTPS hin fayyadamu',
      'reason_ip_link': 'Liinkiin kallattiin teessoo IP dhaqa',
      'reason_credentials_link': 'Liinkiin odeeffannoo seensaa dhokataa qaba',
      'reason_risky_domain': 'Liinkiin xumura domeenii balaa qabu fayyadama',
      'reason_guaranteed_returns':
          'Buʼaa invastimantii mirkanaaʼe ykn olaanaa waadaa gala',
      'reason_advance_fee':
          'Maallaqa, liqii ykn badhaasa argachuuf kaffaltii duraa gaafata',
      'reason_remote_access': 'Sagantaa tooʼannaa fagoo akka feʼu gaafata',
      'reason_payment_return':
          'Kaffaltiin dogoggoraan ergame jedhee maallaqa deebisu gaafata',
      'reason_no_scam_phrases':
          'Jechoonni gowwoomsaa ifaa hin argamne; kaffaltii appii ofiisaa keessatti mirkaneessi.',
      'cached_indicator_match':
          'Mallattoo gowwoomsaa hawaasaa kan ilaalame waliin wal fakkaata.',
    },
    'ti': {
      'language': 'ቋንቋ ድሕነት',
      'safe': 'ግሉጽ ምልክት ሓደጋ ኣይተረኽበን',
      'suspicious': 'ኣጠራጣሪ',
      'scam': 'ምትላል ክኸውን ይኽእል',
      'risk': 'ደረጃ ሓደጋ',
      'low': 'ትሑት',
      'medium': 'ማእከላይ',
      'high': 'ልዑል',
      'reasons': 'ስለምንታይ ከም ዝተለለየ',
      'message_analyzer': 'መርማሪ መልእኽቲ',
      'ai_voice_assistant': 'ሓጋዚ ድምጺ AI',
      'ask_fraud_safety': 'ብዛዕባ ድሕነት ምትላል ሕተት...',
      'paste_msg': 'ንምርመራ መልእኽቲ ኣብዚ ለጥፍ',
      'check': 'መልእኽቲ መርምር',
      'thinking': 'ይሓስብ ኣሎ...',
      'ask_fraudguard_ai': 'ንFraudGuard AI ሕተት',
      'ai_response': 'መልሲ AI',
      'speak_warning': 'መጠንቀቕታ ኣንብብ',
      'speech_input_unavailable': 'ኣብዚ መሳርሒ እዚ ቋንቋ ብድምጺ ክፍለጥ ኣይክእልን።',
      'speech_output_unavailable': 'ኣብዚ መሳርሒ ድምጺ ናይዚ ቋንቋ ኣይተጸዓነን።',
      'sender_identity_caution':
          'ኣብ SMS ዝርአ ስም ለኣኺ መን ከም ዝለኣኾ ኣየረጋግጽን። ክፍሊት ኣብ ወግዓዊ መተግበሪ ኣረጋግጽ።',
      'warning_voice':
          'መጠንቀቕታ። እዚ መልእኽቲ ናይ ምትላል ምልክታት ክህልዎ ይኽእል። ፒን ወይ ናይ ሓንሳብ ኮድ ኣይትሃብ። ኣብ ወግዓዊ መተግበሪ ኣረጋግጽ።',
      'reason_prize': 'ምትላል ሽልማት ወይ ሎተሪ',
      'reason_suspension': 'ኣካውንትካ ክዕጾ እዩ ኢሉ የፈራርሕ',
      'reason_verify': 'ኣካውንትካ ከተረጋግጽ ይሓትት',
      'reason_secrets': 'ፒን፣ ምስጢራዊ ቃል ወይ ናይ ሓንሳብ ኮድ ይሓትት',
      'reason_urgency': 'ሓሶት ቅልጡፍነት ይፈጥር',
      'reason_return': 'ምትላል ገንዘብ ክምለስ ጸቕጢ',
      'reason_link': 'ሊንክ ኣለዎ',
      'reason_short_link': 'ሓጺር ሊንክ ይጥቀም',
      'reason_insecure_link': 'ሊንኩ HTTPS ኣይጥቀምን',
      'reason_ip_link': 'ሊንኩ ብቐጥታ ናብ IP ኣድራሻ ይኸይድ',
      'reason_credentials_link': 'ሊንኩ ዝተሓብአ መእተዊ ሓበሬታ ኣለዎ',
      'reason_risky_domain': 'ሊንኩ ኣጠራጣሪ መወዳእታ ድረ-ገጽ ይጥቀም',
      'reason_guaranteed_returns': 'ውሑስ ወይ ኣዝዩ ልዑል ናይ ኢንቨስትመንት ትርፊ ቃል ይኣቱ',
      'reason_advance_fee': 'ገንዘብ፣ ልቓሕ ወይ ሽልማት ንምልቃቕ ኣቐዲሙ ክፍሊት ይሓትት',
      'reason_remote_access': 'ናይ ርሑቕ ቁጽጽር ፕሮግራም ክትጽዕን ይሓትት',
      'reason_payment_return': 'ክፍሊት ብጌጋ ተላኢኹ ኢሉ ገንዘብ ክትመልስ ይሓትት',
      'reason_no_scam_phrases': 'ግሉጽ ሓረግ ምትላል ኣይተረኽበን፤ ኣብ ወግዓዊ መተግበሪ ኣረጋግጽ።',
      'cached_indicator_match': 'ምስ ዝተገምገመ ናይ ማሕበረሰብ ምልክት ምትላል ይመሳሰል።',
    },
    'so': {
      'language': 'Luuqadda badbaadada',
      'safe': 'Calaamado khatar oo cad lama helin',
      'suspicious': 'Shaki leh',
      'scam': 'Waxay u badan tahay khiyaano',
      'risk': 'Heerka khatarta',
      'low': 'Hoose',
      'medium': 'Dhexdhexaad',
      'high': 'Sare',
      'reasons': 'Sababta loo calaamadeeyay',
      'message_analyzer': 'Falanqeeyaha farriinta',
      'ai_voice_assistant': 'Kaaliyaha codka AI',
      'ask_fraud_safety': 'Weydii badbaadada khiyaanada...',
      'paste_msg': 'Halkan ku dheji farriinta si loo hubiyo',
      'check': 'Falanqee farriinta',
      'thinking': 'Wuu fikirayaa...',
      'ask_fraudguard_ai': 'Weydii FraudGuard AI',
      'ai_response': 'Jawaabta AI',
      'speak_warning': 'Akhri digniinta',
      'speech_input_unavailable':
          'Qalabkani ma aqoonsan karo hadalka luqaddan.',
      'speech_output_unavailable': 'Codka luqaddan laguma rakibin qalabkan.',
      'sender_identity_caution':
          'Magaca diraha ee SMS-ku muujiyo ma xaqiijiyo qofka diray. Lacagta ka hubi abka rasmiga ah ee adeeg-bixiyaha.',
      'warning_voice':
          'Digniin. Farriintan waxaa ku jiri kara calaamado khiyaano. Ha wadaagin lambarkaaga sirta ama koodhka hal mar la isticmaalo. Ka hubi abka rasmiga ah.',
      'reason_prize': 'Khiyaano abaalmarin ama bakhtiyaa-nasiib',
      'reason_suspension': 'Waxay ku hanjabaysaa in akoonka la xannibayo',
      'reason_verify': 'Waxay ku weydiinaysaa inaad akoonka xaqiijiso',
      'reason_secrets':
          'Waxay ku weydiinaysaa PIN, eray sir ah, ama koodh hal mar ah',
      'reason_urgency': 'Waxay abuuraysaa degdeg been ah',
      'reason_return': 'Cadaadis lacag celin ama wareejin khaldan',
      'reason_link': 'Waxay leedahay xiriiriye',
      'reason_short_link': 'Waxay adeegsanaysaa xiriiriye gaaban',
      'reason_insecure_link': 'Xiriiriyuhu ma isticmaalo HTTPS',
      'reason_ip_link': 'Xiriiriyuhu wuxuu toos u tilmaamayaa cinwaan IP',
      'reason_credentials_link': 'Xiriiriyuhu wuxuu qariyaa xogta gelitaanka',
      'reason_risky_domain':
          'Xiriiriyuhu wuxuu adeegsadaa dhammaad domain khatar leh',
      'reason_guaranteed_returns':
          'Waxay ballanqaadaysaa faa’iido maalgashi oo la hubo ama aan caadi ahayn',
      'reason_advance_fee':
          'Waxay dalbanaysaa lacag hore si loo sii daayo lacag, deyn, ama abaalmarin',
      'reason_remote_access':
          'Waxay ku weydiinaysaa inaad rakibto barnaamij kontorool fog',
      'reason_payment_return':
          'Waxay sheegaysaa in lacag si khaldan loo diray oo waxay ku weydiinaysaa lacag celin',
      'reason_no_scam_phrases':
          'Weedho khiyaano oo cad lama helin; lacagta ka hubi abka rasmiga ah.',
      'cached_indicator_match':
          'Waxay la mid tahay calaamad khiyaano bulsho oo la eegay.',
    },
  };

  static String text(String key) =>
      _text[languageCode]?[key] ?? _text['en']![key] ?? key;

  static String reason(String value) {
    final normalized = value.toLowerCase();
    final matches = <(String, String)>[
      ('prize / lottery bait', 'reason_prize'),
      ('threatens account suspension', 'reason_suspension'),
      ('asks you to verify your account', 'reason_verify'),
      ('asks for otp / pin / password', 'reason_secrets'),
      ('creates false urgency', 'reason_urgency'),
      ('wrong-transfer reversal scam', 'reason_return'),
      ('contains a link', 'reason_link'),
      ('shortened link', 'reason_short_link'),
      ('does not use https', 'reason_insecure_link'),
      ('points directly to an ip address', 'reason_ip_link'),
      ('credentials hide the actual destination', 'reason_credentials_link'),
      ('high-risk top-level domain', 'reason_risky_domain'),
      ('internationalized domain', 'reason_risky_domain'),
      (
        'guaranteed or unusually high investment returns',
        'reason_guaranteed_returns'
      ),
      ('upfront payment to release', 'reason_advance_fee'),
      ('remote-access or screen-sharing software', 'reason_remote_access'),
      ('payment was sent by mistake', 'reason_payment_return'),
      (
        'requests money back after claiming a payment was sent',
        'reason_payment_return'
      ),
      ('no obvious scam phrases found', 'reason_no_scam_phrases'),
    ];
    for (final (phrase, key) in matches) {
      if (normalized.contains(phrase)) return text(key);
    }
    return value;
  }
}
