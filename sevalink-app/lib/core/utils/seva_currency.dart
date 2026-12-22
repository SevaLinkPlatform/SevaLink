/// Formatting helpers for Sri Lankan Rupee amounts and full rate units.
class SevaCurrency {
  SevaCurrency._();

  /// Formats [amount] in Sri Lankan Rupees as `'Rs. 4,500'`.
  static String formatLkr(num amount) {
    if (!amount.isFinite) return 'Rs. 0';
    final isNegative = amount < 0;
    final rounded = amount.abs().round();
    final digits = rounded.toString();
    final buffer = StringBuffer();

    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) {
        buffer.write(',');
      }
      buffer.write(digits[i]);
    }

    return isNegative ? '-Rs. $buffer' : 'Rs. $buffer';
  }

  /// Maps a backend rate type string to a full readable unit (`'per hour'` or `'per task'`).
  static String formatRateUnit(String? rateType) {
    final normalized = (rateType ?? '').trim().toUpperCase();
    if (normalized == 'HOURLY' ||
        normalized == 'HOUR' ||
        normalized == 'PER_HOUR' ||
        normalized == 'PER HOUR') {
      return 'per hour';
    }
    return 'per task';
  }

  /// Formats a combined currency + unit string, e.g. `'Rs. 4,500 per task'`.
  static String formatRate(num amount, String? rateType) {
    return '${formatLkr(amount)} ${formatRateUnit(rateType)}';
  }
}
