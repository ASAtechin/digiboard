// The words a screen draws itself, in the language the school chose for it
// (SC-B): English, Hindi, or both (Hindi after English). What the school typed
// (lessons, rooms, notices, events, posters, the running line) shows as typed.
//
// Cards come from the platform in English with each line's field name and raw
// value; the screen puts the heading, the labels and the fixed words of a card
// in Hindi from the tables below. A word without Hindi stays English.
//
// The Hindi here is a first draft: it must be reviewed by a person before any
// school's screens are set to Hindi (docs/design/2026-12-ui-ux-guidelines.md,
// "Hindi comes in two phases").

/// The screen's own words, in its language.
class ScreenWords {
  /// en, hi or both.
  final String language;
  const ScreenWords(this.language);

  static const english = ScreenWords('en');

  bool get _hindi => language == 'hi' || language == 'both';

  /// One line: "Next", "आगामी", or "Next · आगामी".
  String t(String en) {
    final hi = _words[en];
    if (!_hindi || hi == null) return en;
    return language == 'hi' ? hi : '$en · $hi';
  }

  /// A heading: in both languages, Hindi goes on its own line under English.
  String stacked(String en) {
    final hi = _words[en];
    if (!_hindi || hi == null) return en;
    return language == 'hi' ? hi : '$en\n$hi';
  }

  /// A card's heading, by its type (the English heading when there is no Hindi).
  String cardHeading(String type, String english) {
    final hi = _cardHeadings[type];
    if (!_hindi || hi == null) return english;
    return language == 'hi' ? hi : '$english · $hi';
  }

  /// A card line's label, by the field's name.
  String cardLabel(String? key, String english) {
    final hi = key == null ? null : _fieldLabels[key] ?? _words[english];
    if (!_hindi || hi == null) return english;
    return language == 'hi' ? hi : english;
  }

  /// A card line's text: fixed words (an enum's values) are translated; names, codes and numbers are not.
  String cardText(String english) {
    final hi = _enumWords[english];
    if (!_hindi || hi == null) return english;
    return language == 'hi' ? hi : '$english · $hi';
  }
}

const _words = <String, String>{
  'Whole school': 'पूरा विद्यालय',
  "Notice boards are not in this school's plan.": 'सूचना बोर्ड इस विद्यालय की योजना में नहीं हैं।',
  'Please contact the school office.': 'कृपया विद्यालय कार्यालय से संपर्क करें।',
  'Until': 'तक',
  'Staff room': 'स्टाफ़ रूम',
  "Today's substitutions": 'आज की बदली कक्षाएँ',
  'No substitutions still to come today.': 'आज कोई और बदली कक्षा नहीं है।',
  'When': 'समय',
  'Class': 'कक्षा',
  'Subject': 'विषय',
  'Covered by': 'लेने वाले',
  'Instead of': 'के स्थान पर',
  'Room': 'कमरा',
  'Updated': 'अपडेट',
  'Not updated since': 'तब से अपडेट नहीं',
  'LIVE NOW': 'अभी चल रहा है',
  'COMPLETED': 'समाप्त',
  'NEXT': 'अगला',
  'UPCOMING': 'आगे',
  'ANNOUNCEMENT': 'घोषणा',
  'POSTER': 'पोस्टर',
  'Offline: showing today\'s saved timetable': 'ऑफ़लाइन: आज की सहेजी गई समय-सारणी',
  'Changes made since then are not shown.': 'उसके बाद के बदलाव नहीं दिखाए गए हैं।',
  'Timetable unavailable: no connection, and no saved timetable for today.': 'समय-सारणी उपलब्ध नहीं: कनेक्शन नहीं है, और आज की कोई सहेजी गई समय-सारणी नहीं है।',
  'This screen cannot confirm it is up to date.': 'यह स्क्रीन पुष्टि नहीं कर सकती कि जानकारी नई है।',
  'Alert status unavailable: this screen cannot reach the school server. Follow staff instructions.':
      'अलर्ट की स्थिति उपलब्ध नहीं: यह स्क्रीन विद्यालय के सर्वर से नहीं जुड़ पा रही। स्टाफ़ के निर्देशों का पालन करें।',
};

const _cardHeadings = <String, String>{
  'screens.event': 'कार्यक्रम',
  'timetable.substitution': 'आज की बदली कक्षाएँ',
  'transport.bus_delay': 'बस में देरी',
  'exams.timetable': 'आज की परीक्षाएँ',
  'homework.online_class_today': 'आज की ऑनलाइन कक्षाएँ',
  'parents.ptm_today': 'आज अभिभावक-शिक्षक बैठक',
};

const _fieldLabels = <String, String>{
  'className': 'कक्षा',
  'section': 'वर्ग',
  'subject': 'विषय',
  'room': 'कमरा',
  'period': 'कालांश',
  'startsAt': 'शुरू',
  'endsAt': 'समाप्त',
  'from': 'से',
  'until': 'तक',
  'route': 'रूट',
  'direction': 'यात्रा',
  'delay': 'देरी',
  'status': 'स्थिति',
  'state': 'स्थिति',
  'exam': 'परीक्षा',
  'location': 'स्थान',
  'teacher': 'लेने वाले',
  'absentTeacher': 'के स्थान पर',
};

const _enumWords = <String, String>{
  'Morning': 'सुबह',
  'Afternoon': 'दोपहर',
  'Running late': 'देर से चल रही है',
  'Not running today': 'आज नहीं चलेगी',
  'Later today': 'आज बाद में',
  'On now': 'अभी चल रही है',
};
