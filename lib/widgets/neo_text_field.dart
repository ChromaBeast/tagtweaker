import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tag_tweaker/themes/neo_brutal_theme.dart';

/// Neo-Brutal text field with a visible label above it and an error message
/// below. Placeholders only hint at format; they never replace the label.
class NeoTextField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String? errorText;
  final String? hintText;
  final String? prefixText;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;
  final int? maxLength;
  final int maxLines;
  final ValueChanged<String>? onChanged;

  /// Called when the field loses focus (used for blur-first validation).
  final VoidCallback? onBlur;

  const NeoTextField({
    super.key,
    required this.label,
    required this.controller,
    this.errorText,
    this.hintText,
    this.prefixText,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
    this.maxLength,
    this.maxLines = 1,
    this.onChanged,
    this.onBlur,
  });

  @override
  Widget build(BuildContext context) {
    final hasError = errorText != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: NeoBrutalTheme.heading.copyWith(
            fontSize: 12,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: NeoBrutalTheme.brutalBox(
            color: NeoBrutalColors.white,
            borderColor: hasError
                ? NeoBrutalColors.orange
                : NeoBrutalColors.black,
            borderWidth: 3,
            shadowColor: hasError
                ? NeoBrutalColors.orange
                : NeoBrutalColors.black,
            shadowOffset: 3,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (prefixText != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 14,
                  ),
                  decoration: const BoxDecoration(
                    border: Border(
                      right: BorderSide(color: NeoBrutalColors.black, width: 2),
                    ),
                  ),
                  child: Text(
                    prefixText!,
                    style: NeoBrutalTheme.heading.copyWith(
                      fontSize: 14,
                      color: NeoBrutalColors.black,
                    ),
                  ),
                ),
              Expanded(
                child: Focus(
                  onFocusChange: (focused) {
                    if (!focused) onBlur?.call();
                  },
                  child: TextField(
                    controller: controller,
                    onChanged: onChanged,
                    keyboardType: keyboardType,
                    textCapitalization: textCapitalization,
                    inputFormatters: inputFormatters,
                    maxLength: maxLength,
                    maxLines: maxLines,
                    minLines: maxLines > 1 ? 3 : 1,
                    style: NeoBrutalTheme.body.copyWith(
                      fontSize: 16,
                      color: NeoBrutalColors.black,
                    ),
                    decoration: InputDecoration(
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      counterText: '',
                      hintText: hintText,
                      hintStyle: NeoBrutalTheme.body.copyWith(
                        fontSize: 16,
                        color: NeoBrutalColors.lightGrey,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 14,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.error_outline,
                size: 16,
                color: NeoBrutalColors.orange,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  errorText!,
                  style: NeoBrutalTheme.body.copyWith(
                    fontSize: 13,
                    color: NeoBrutalColors.orange,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
