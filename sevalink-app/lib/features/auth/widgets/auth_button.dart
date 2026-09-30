import 'package:flutter/material.dart';
import '../../../shared/widgets/seva_widgets.dart';

class AuthButton extends StatelessWidget {
  final String text;
  final VoidCallback onPressed;
  final bool isLoading;

  const AuthButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return SevaButton(
      label: text,
      loading: isLoading,
      onPressed: onPressed,
    );
  }
}
