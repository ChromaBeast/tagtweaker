import 'package:flutter/material.dart';
import 'package:tag_tweaker/themes/neo_brutal_theme.dart';

/// Neo-Brutal confirmation dialog. The confirm button is labelled with the
/// action it performs (for example "DELETE PRODUCT"), never "OK".
///
/// Resolves to true when confirmed and false when cancelled or dismissed.
class NeoConfirmDialog extends StatelessWidget {
  final String title;
  final String message;
  final String confirmLabel;
  final bool destructive;

  const NeoConfirmDialog({
    super.key,
    required this.title,
    required this.message,
    required this.confirmLabel,
    this.destructive = false,
  });

  static Future<bool> show(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
    bool destructive = false,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => NeoConfirmDialog(
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        destructive: destructive,
      ),
    );
    return confirmed ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: NeoBrutalTheme.brutalBox(
          color: NeoBrutalColors.white,
          borderColor: NeoBrutalColors.black,
          shadowColor: NeoBrutalColors.black,
          shadowOffset: 8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: NeoBrutalTheme.heading.copyWith(
                fontSize: 20,
                color: NeoBrutalColors.black,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              message,
              style: NeoBrutalTheme.body.copyWith(
                fontSize: 14,
                color: NeoBrutalColors.black,
              ),
            ),
            const SizedBox(height: 24),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 12,
              runSpacing: 12,
              children: [
                _DialogButton(
                  key: const Key('confirmCancel'),
                  label: 'CANCEL',
                  color: NeoBrutalColors.white,
                  onTap: () => Navigator.pop(context, false),
                ),
                _DialogButton(
                  key: const Key('confirmAccept'),
                  label: confirmLabel,
                  color: destructive
                      ? NeoBrutalColors.orange
                      : NeoBrutalColors.lime,
                  onTap: () => Navigator.pop(context, true),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DialogButton extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _DialogButton({
    super.key,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        alignment: Alignment.center,
        decoration: NeoBrutalTheme.brutalBox(
          color: color,
          borderColor: NeoBrutalColors.black,
          shadowColor: NeoBrutalColors.black,
          shadowOffset: 2,
        ),
        child: Text(
          label,
          style: NeoBrutalTheme.heading.copyWith(
            fontSize: 14,
            color: NeoBrutalColors.black,
          ),
        ),
      ),
    );
  }
}
