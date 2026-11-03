/// Turns what a farmer types into the international form Firebase needs
/// (+263771234567), or null if it cannot be a phone number.
///
/// A number starting with 0 is read as Zimbabwean (0771234567 becomes
/// +263771234567), since that is where the app is used. A number starting with
/// 263 gets its plus sign. Anything else must already start with + and a
/// country code.
String? normalisePhoneNumber(String input) {
  final cleaned = input.replaceAll(RegExp(r'[\s\-().]'), '');
  if (cleaned.isEmpty) return null;

  String international;
  if (cleaned.startsWith('+')) {
    international = cleaned;
  } else if (cleaned.startsWith('00')) {
    international = '+${cleaned.substring(2)}';
  } else if (cleaned.startsWith('263')) {
    international = '+$cleaned';
  } else if (cleaned.startsWith('0')) {
    international = '+263${cleaned.substring(1)}';
  } else {
    return null;
  }

  // + then 8 to 15 digits, the range E.164 allows, and no leading zero.
  return RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(international) ? international : null;
}
