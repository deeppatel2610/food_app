class Validators {
  Validators._();

  static final RegExp _emailRegExp =
      RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');

  static String? email(
    String? value, {
    bool trimBeforeCheck = false,
    String emptyMessage = 'Please enter your email',
    String invalidMessage = 'Please enter a valid email address',
  }) {
    final effective = trimBeforeCheck ? value?.trim() : value;
    if (effective == null || effective.isEmpty) {
      return emptyMessage;
    }
    if (!_emailRegExp.hasMatch(effective)) {
      return invalidMessage;
    }
    return null;
  }

  static String? password(
    String? value, {
    String emptyMessage = 'Please enter your password',
    String minLengthMessage = 'Password must be at least 6 characters long',
    int minLength = 6,
  }) {
    if (value == null || value.isEmpty) {
      return emptyMessage;
    }
    if (value.length < minLength) {
      return minLengthMessage;
    }
    return null;
  }

  static String? requiredField(
    String? value, {
    bool trim = false,
    String message = 'Required',
  }) {
    final effective = trim ? value?.trim() : value;
    if (effective == null || effective.isEmpty) {
      return message;
    }
    return null;
  }
}
