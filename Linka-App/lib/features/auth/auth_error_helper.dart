String authFriendlyError(String raw) {
  final lower = raw.toLowerCase();
  if (lower.contains('network') || lower.contains('socket')) {
    return 'Network error. Please check your connection.';
  }
  if (lower.contains('password') || lower.contains('invalid')) {
    return 'Unable to complete this action. Please try again.';
  }
  if (lower.contains('email') || lower.contains('already')) {
    return 'There was a problem with your email or account. Please verify and try again.';
  }
  if (lower.contains('rate limit') || lower.contains('too many requests')) {
    return 'Too many attempts. Please wait a moment and try again.';
  }
  if (lower.contains('sending recovery email') ||
      lower.contains('email') ||
      lower.contains('500')) {
    return 'Could not send reset email. Please try again shortly.';
  }
  if (lower.contains('not found') || lower.contains('invalid email')) {
    return 'If this email is registered, a link will be sent.';
  }
  return raw.length < 50 ? raw : 'Something went wrong. Please try again.';
}
