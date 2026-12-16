import 'package:flutter/material.dart';
import '../../data/moderation_repository.dart';
import '../../domain/report_target_type.dart';

/// Asks the user why they are reporting something.
///
/// Returns the reason text to store (at most 500 characters), or null if the
/// user cancelled.
Future<String?> showReportDialog(
  BuildContext context, {
  String title = 'Report content',
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => _ReportDialog(title: title),
  );
}

class _ReportDialog extends StatefulWidget {
  final String title;

  const _ReportDialog({required this.title});

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  ReportReason? _selected;
  final _detailsController = TextEditingController();

  @override
  void dispose() {
    _detailsController.dispose();
    super.dispose();
  }

  void _submit() {
    final reason = _selected;
    if (reason == null) return;
    final details = _detailsController.text.trim();
    final text = details.isEmpty ? reason.label : '${reason.label}: $details';
    Navigator.of(context).pop(ModerationRepository.clampReason(text));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Why are you reporting this? Reports are anonymous to the other user and reviewed by the UniUnion team.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            for (final reason in ReportReason.values)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(
                  _selected == reason
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: _selected == reason
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                ),
                title: Text(reason.label),
                selected: _selected == reason,
                onTap: () => setState(() => _selected = reason),
              ),
            const SizedBox(height: 8),
            TextField(
              controller: _detailsController,
              maxLength: ModerationRepository.maxReasonLength,
              maxLines: 3,
              minLines: 2,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: _selected == ReportReason.other
                    ? 'Tell us what is wrong (optional)'
                    : 'Add details (optional)',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _selected == null ? null : _submit,
          child: const Text('Submit report'),
        ),
      ],
    );
  }
}
