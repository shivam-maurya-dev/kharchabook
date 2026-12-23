import 'package:intl/intl.dart';

class AppCurrency {
  final String code;
  final String symbol;
  final String locale;
  const AppCurrency(this.code, this.symbol, this.locale);
}

const currencies = <AppCurrency>[
  AppCurrency('INR', '₹', 'en_IN'),
  AppCurrency('USD', '\$', 'en_US'),
  AppCurrency('EUR', '€', 'en_GB'),
  AppCurrency('GBP', '£', 'en_GB'),
  AppCurrency('AED', 'د.إ', 'en_AE'),
];

AppCurrency currencyByCode(String code) =>
    currencies.firstWhere((c) => c.code == code, orElse: () => currencies.first);

String formatMoney(double amount, AppCurrency c) =>
    NumberFormat.currency(locale: c.locale, symbol: c.symbol, decimalDigits: 0)
        .format(amount);
