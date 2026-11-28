/// Form validators. Each returns an error message, or null when valid.
class Validators {
  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static String? name(String v) =>
      v.trim().length < 2 ? 'Enter your full name' : null;

  static String? email(String v) =>
      _email.hasMatch(v.trim()) ? null : 'Enter a valid email address';

  static String? password(String v) =>
      v.length < 8 ? 'Password must be at least 8 characters' : null;

  static String? confirm(String v, String original) =>
      v != original ? 'Passwords do not match' : null;
}
