class Validators {
  static String? amount(String? v) {
    if (v == null || v.trim().isEmpty) return 'Amount is required';
    final n = double.tryParse(v.trim());
    if (n == null) return 'Enter a valid number';
    if (n <= 0) return 'Amount must be greater than 0';
    if (n > 100000000) return 'Amount is too large';
    return null;
  }

  static String? required(String? v, String label) =>
      (v == null || v.trim().isEmpty) ? '$label is required' : null;

  static String? pin(String? v) {
    if (v == null || v.length != 4 || int.tryParse(v) == null) {
      return 'PIN must be exactly 4 digits';
    }
    return null;
  }
}
