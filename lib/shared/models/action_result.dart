enum ActionStatus { success, warning, error }

/// Outcome of a user-triggered action, returned by providers so pages can turn
/// it into a snack bar and/or navigation without holding any logic.
class ActionResult {
  final ActionStatus status;
  final String message;

  /// Optional payload (e.g. a new verification id).
  final String? data;

  const ActionResult.success(this.message, {this.data})
      : status = ActionStatus.success;
  const ActionResult.warning(this.message)
      : status = ActionStatus.warning,
        data = null;
  const ActionResult.error(this.message)
      : status = ActionStatus.error,
        data = null;

  /// Error result from a caught object. Strips the `Exception: ` prefix that
  /// `Exception.toString()` adds, so users see just the message.
  factory ActionResult.fromError(Object error, {String prefix = ''}) {
    final text = error.toString().replaceFirst(RegExp(r'^Exception: '), '');
    return ActionResult.error('$prefix$text');
  }

  bool get isSuccess => status == ActionStatus.success;
}
