/// Shared phone-number normalization and suffix matching utilities.
class PhoneUtils {
  PhoneUtils._();

  static final RegExp _nonDigits = RegExp(r'[^0-9]');

  /// Strips spaces, symbols, dashes, and country-code '+' signs, leaving digits only.
  static String normalize(String number) => number.replaceAll(_nonDigits, '');

  /// Matches two phone numbers either by exact digits or by >= 7-digit suffix.
  static bool numbersMatch(String num1, String num2) {
    final n1 = normalize(num1);
    final n2 = normalize(num2);
    if (n1.isEmpty || n2.isEmpty) return false;
    return n1 == n2 ||
        (n1.length >= 7 && n2.endsWith(n1)) ||
        (n2.length >= 7 && n1.endsWith(n2));
  }
}
