import 'package:flutter/material.dart';

/// Accessible text field with a permanent label, a compliant error message
/// bound to the field, autofill hints and a 48px+ input row.
///
/// Use [AppTextField.email], [AppTextField.password] etc. for the autofill
/// lists. Never rely on [hint] alone: it disappears as soon as the user types
/// and is not an accessible name.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.validator,
    this.errorText,
    this.autofillHints,
    this.keyboardType,
    this.autocorrect = true,
    this.obscureText = false,
    this.prefixIcon,
    this.suffixIcon,
    this.focusNode,
    this.autofocus = false,
    this.onChanged,
    this.onSubmitted,
    this.enabled = true,
    this.maxLines = 1,
    this.textCapitalization = TextCapitalization.none,
    this.semanticsLabel,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final String? Function(String?)? validator;
  final String? errorText;
  final Iterable<String>? autofillHints;
  final TextInputType? keyboardType;
  final bool autocorrect;
  final bool obscureText;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final FocusNode? focusNode;
  final bool autofocus;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool enabled;
  final int maxLines;
  final TextCapitalization textCapitalization;

  /// Overrides the accessible name when the visible label is too terse.
  final String? semanticsLabel;

  static const List<String> emailHints = [AutofillHints.email];
  static const List<String> passwordHints = [AutofillHints.password];
  static const List<String> newPasswordHints = [AutofillHints.newPassword];
  static const List<String> nameHints = [AutofillHints.name];

  @override
  Widget build(BuildContext context) {
    final field = TextFormField(
      controller: controller,
      focusNode: focusNode,
      autofocus: autofocus,
      enabled: enabled,
      validator: validator,
      autofillHints: autofillHints,
      keyboardType: keyboardType,
      autocorrect: autocorrect,
      obscureText: obscureText,
      onChanged: onChanged,
      onFieldSubmitted: onSubmitted,
      maxLines: maxLines,
      textCapitalization: textCapitalization,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        errorText: errorText,
        prefixIcon: prefixIcon,
        suffixIcon: suffixIcon,
      ),
    );

    // TextField/TextFormField already expose name, role and value. Only add an
    // outer Semantics node when the caller wants to override the name.
    if (semanticsLabel == null) return field;
    return Semantics(label: semanticsLabel, textField: true, child: field);
  }
}
