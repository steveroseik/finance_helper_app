class TransactionValidator {
  static String? validateAmount(String? value) {
    if (value == null || value.trim().isEmpty) return 'Amount is required';
    final amt = double.tryParse(value.trim());
    if (amt == null) return 'Enter a valid number';
    if (amt <= 0) return 'Amount must be greater than zero';
    return null;
  }

  /// Returns a warning string (non-blocking) for future-dated expenses.
  static String? warnFutureDate(DateTime date, String transactionType) {
    if (transactionType == 'income') return null;
    if (date.isAfter(DateTime.now())) {
      return 'Date is in the future — is this intentional?';
    }
    return null;
  }

  /// Returns an error if payment exceeds remaining balance.
  static String? validateDebtPayment({
    required int paymentMinor,
    required int remainingMinor,
  }) {
    if (paymentMinor <= 0) return 'Payment must be greater than zero';
    if (paymentMinor > remainingMinor) {
      return 'Payment exceeds remaining balance';
    }
    return null;
  }
}
