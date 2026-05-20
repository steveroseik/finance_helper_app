class Money {
  static const _decimalPlaces = {
    // Zero-decimal currencies
    'JPY': 0, 'KRW': 0, 'VND': 0, 'IDR': 0, 'MGA': 0,
    'BIF': 0, 'CLP': 0, 'DJF': 0, 'GNF': 0, 'ISK': 0,
    'KMF': 0, 'PYG': 0, 'RWF': 0, 'UGX': 0, 'XAF': 0,
    'XOF': 0, 'XPF': 0,
    // Three-decimal currencies
    'KWD': 3, 'BHD': 3, 'OMR': 3, 'TND': 3, 'JOD': 3,
  };

  static int decimals(String currency) =>
      _decimalPlaces[currency.toUpperCase()] ?? 2;

  /// Formats minor units to a human-readable string without currency code.
  /// e.g. format(12345, 'USD') → '123.45'
  ///      format(12345, 'JPY') → '12345'
  ///      format(12345, 'KWD') → '12.345'
  static String format(int minor, String currency) {
    final d = decimals(currency);
    final amt = minor.abs() / _pow10(d);
    return amt.toStringAsFixed(d);
  }

  /// Converts a display amount to minor units.
  /// e.g. toMinor(123.45, 'USD') → 12345
  ///      toMinor(12345, 'JPY') → 12345
  static int toMinor(double amount, String currency) {
    final d = decimals(currency);
    return (amount * _pow10(d)).round();
  }

  static double _pow10(int n) => const [1.0, 10.0, 100.0, 1000.0][n.clamp(0, 3)];
}
