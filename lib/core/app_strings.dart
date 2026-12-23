/// Simple in-app localisation for main labels (English / Hindi / Gujarati).
/// Category names stay in English so stored data and reports remain stable.
class AppStrings {
  final String code;
  const AppStrings(this.code);
  static const supported = {'en': 'English', 'hi': 'हिन्दी', 'gu': 'ગુજરાતી'};
  String t(String key) => _maps[code]?[key] ?? _maps['en']![key] ?? key;
  static const _maps = <String, Map<String, String>>{
    'en': {
      'home': 'Home', 'history': 'History', 'reports': 'Reports',
      'settings': 'Settings', 'add': 'Add', 'income': 'Income',
      'expense': 'Expense', 'transfer': 'Transfer', 'saved': 'Saved',
      'totalBalance': 'Total balance (all wallets)',
      'upcomingBills': 'Upcoming bills', 'recent': 'Recent transactions',
      'seeAll': 'See all', 'language': 'Language', 'darkMode': 'Dark mode',
      'currency': 'Currency', 'wallets': 'Wallets & Accounts',
      'budgets': 'Budgets', 'goals': 'Savings Goals',
      'reminders': 'Bill Reminders', 'categories': 'Categories',
      'addTransaction': 'Add Transaction', 'editTransaction': 'Edit Transaction',
      'amount': 'Amount', 'category': 'Category', 'wallet': 'Wallet',
      'save': 'Save', 'cancel': 'Cancel', 'delete': 'Delete', 'undo': 'Undo',
      'noTransactions': 'No transactions yet',
      'noTransactionsSub': 'Tap Add to record your first income or expense.',
      'thisMonthByCategory': 'by category', 'last6Months': 'Last 6 months expense',
      'monthlyBudget': 'Monthly budget', 'budgetExceeded': 'Budget exceeded!',
      'budgetAlmostFull': 'Budget almost full',
    },
    'hi': {
      'home': 'होम', 'history': 'इतिहास', 'reports': 'रिपोर्ट',
      'settings': 'सेटिंग्स', 'add': 'जोड़ें', 'income': 'आय',
      'expense': 'खर्च', 'transfer': 'ट्रांसफर', 'saved': 'बचत',
      'totalBalance': 'कुल बैलेंस (सभी वॉलेट)',
      'upcomingBills': 'आने वाले बिल', 'recent': 'हाल के लेनदेन',
      'seeAll': 'सभी देखें', 'language': 'भाषा', 'darkMode': 'डार्क मोड',
      'currency': 'मुद्रा', 'wallets': 'वॉलेट और खाते',
      'budgets': 'बजट', 'goals': 'बचत लक्ष्य',
      'reminders': 'बिल रिमाइंडर', 'categories': 'श्रेणियाँ',
      'addTransaction': 'लेनदेन जोड़ें', 'editTransaction': 'लेनदेन बदलें',
      'amount': 'राशि', 'category': 'श्रेणी', 'wallet': 'वॉलेट',
      'save': 'सेव करें', 'cancel': 'रद्द करें', 'delete': 'हटाएँ', 'undo': 'वापस लाएँ',
      'noTransactions': 'अभी कोई लेनदेन नहीं',
      'noTransactionsSub': 'पहली आय या खर्च जोड़ने के लिए जोड़ें दबाएँ।',
      'thisMonthByCategory': 'श्रेणी के अनुसार', 'last6Months': 'पिछले 6 महीने का खर्च',
      'monthlyBudget': 'मासिक बजट', 'budgetExceeded': 'बजट से ज़्यादा खर्च!',
      'budgetAlmostFull': 'बजट लगभग पूरा',
    },
    'gu': {
      'home': 'હોમ', 'history': 'ઇતિહાસ', 'reports': 'રિપોર્ટ',
      'settings': 'સેટિંગ્સ', 'add': 'ઉમેરો', 'income': 'આવક',
      'expense': 'ખર્ચ', 'transfer': 'ટ્રાન્સફર', 'saved': 'બચત',
      'totalBalance': 'કુલ બેલેન્સ (બધા વૉલેટ)',
      'upcomingBills': 'આવનારા બિલ', 'recent': 'તાજેતરના વ્યવહારો',
      'seeAll': 'બધા જુઓ', 'language': 'ભાષા', 'darkMode': 'ડાર્ક મોડ',
      'currency': 'ચલણ', 'wallets': 'વૉલેટ અને ખાતા',
      'budgets': 'બજેટ', 'goals': 'બચત લક્ષ્ય',
      'reminders': 'બિલ રિમાઇન્ડર', 'categories': 'શ્રેણીઓ',
      'addTransaction': 'વ્યવહાર ઉમેરો', 'editTransaction': 'વ્યવહાર બદલો',
      'amount': 'રકમ', 'category': 'શ્રેણી', 'wallet': 'વૉલેટ',
      'save': 'સેવ કરો', 'cancel': 'રદ કરો', 'delete': 'કાઢી નાખો', 'undo': 'પાછું લાવો',
      'noTransactions': 'હજી કોઈ વ્યવહાર નથી',
      'noTransactionsSub': 'પહેલી આવક કે ખર્ચ ઉમેરવા ઉમેરો દબાવો.',
      'thisMonthByCategory': 'શ્રેણી પ્રમાણે', 'last6Months': 'છેલ્લા 6 મહિનાનો ખર્ચ',
      'monthlyBudget': 'માસિક બજેટ', 'budgetExceeded': 'બજેટ કરતાં વધુ ખર્ચ!',
      'budgetAlmostFull': 'બજેટ લગભગ પૂરું',
    },
  };
}
