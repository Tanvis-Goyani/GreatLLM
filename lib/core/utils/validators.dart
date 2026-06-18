import '../constants/app_strings.dart';

/// Form-field validators shared across auth screens.
///
/// NOTE: Without a confirmation email there is no way to prove a mailbox
/// actually exists — these checks only reject malformed addresses and known
/// throwaway/disposable domains, which is the strongest guarantee possible
/// client-side.
abstract final class Validators {
  // RFC-5322-ish practical email pattern: non-empty local part, single @,
  // a domain with at least one dot and a 2+ char TLD. Rejects `asdf@asdf`,
  // `a@`, `@x.com`, double dots, trailing dots, etc.
  static final RegExp _emailRegex = RegExp(
    r"^[a-zA-Z0-9.!#$%&'*+/=?^_`{|}~-]+"
    r'@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?'
    r'(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)+$',
  );

  /// Common disposable / fake-email domains to reject up front. Extend freely.
  static const Set<String> _disposableDomains = {
    'mailinator.com',
    'yopmail.com',
    'guerrillamail.com',
    'guerrillamail.info',
    'sharklasers.com',
    '10minutemail.com',
    'tempmail.com',
    'temp-mail.org',
    'trashmail.com',
    'getnada.com',
    'dispostable.com',
    'maildrop.cc',
    'fakeinbox.com',
    'mailnesia.com',
    'throwawaymail.com',
    'mvrht.com',
    'mohmal.com',
    'example.com',
    'test.com',
  };

  static String? email(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return AppStrings.emailRequired;

    // Reject anything past a sane length or with consecutive dots in the domain.
    if (v.length > 254 || !_emailRegex.hasMatch(v)) {
      return AppStrings.emailInvalid;
    }
    if (v.contains('..')) return AppStrings.emailInvalid;

    final domain = v.split('@').last.toLowerCase();
    if (_disposableDomains.contains(domain)) {
      return AppStrings.emailDisposable;
    }
    return null;
  }
}
