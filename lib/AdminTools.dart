import 'package:flutter/material.dart';
import 'package:fyp1/AppTheme.dart';

/// Shared pieces for the admin's moderation of forum threads and learning
/// materials: an info strip and a "why?" dialog.

/// An info strip at the top of a page (admin view, hidden content).
class AdminNotice extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool danger;

  const AdminNotice({
    super.key,
    required this.icon,
    required this.text,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = danger ? scheme.errorContainer : scheme.secondaryContainer;
    final fg = danger ? scheme.onErrorContainer : scheme.onSecondaryContainer;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppTheme.cornerExtraLarge),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: fg),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium!.copyWith(color: fg),
            ),
          ),
        ],
      ),
    );
  }
}

/// Asks the admin for a reason (at least 3 characters) before hiding or
/// removing something. Returns the reason, or null if cancelled.
Future<String?> askAdminReason(
  BuildContext context, {
  required IconData icon,
  required String title,
  required String message,
  required String action,
}) => showDialog<String>(
  context: context,
  builder: (_) =>
      _ReasonDialog(icon: icon, title: title, message: message, action: action),
);

/// A simple yes/no confirmation. Returns true if confirmed.
Future<bool> confirmAdmin(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message, textAlign: TextAlign.center),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return ok == true;
}

class _ReasonDialog extends StatefulWidget {
  final IconData icon;
  final String title;
  final String message;
  final String action;

  const _ReasonDialog({
    required this.icon,
    required this.title,
    required this.message,
    required this.action,
  });

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      icon: Icon(widget.icon),
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(widget.message, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            autofocus: true,
            maxLength: 300,
            maxLines: 3,
            minLines: 1,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Reason',
              hintText: 'e.g. Inappropriate content',
              errorText: _error,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: scheme.error,
            foregroundColor: scheme.onError,
          ),
          onPressed: () {
            final reason = _controller.text.trim();
            if (reason.length < 3) {
              setState(() => _error = 'Give a short reason.');
              return;
            }
            Navigator.pop(context, reason);
          },
          child: Text(widget.action),
        ),
      ],
    );
  }
}

/// A small red "Hidden" label on cards that an admin has hidden.
class HiddenTag extends StatelessWidget {
  const HiddenTag({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.visibility_off_rounded,
            size: 14,
            color: scheme.onErrorContainer,
          ),
          const SizedBox(width: 4),
          Text(
            'Hidden',
            style: Theme.of(context).textTheme.labelMedium!.copyWith(
              color: scheme.onErrorContainer,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
