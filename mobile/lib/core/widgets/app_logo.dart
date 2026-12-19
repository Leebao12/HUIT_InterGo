import 'package:flutter/material.dart';

/// Shared InternGo identity, using the original supplied artwork.
class AppLogo extends StatelessWidget {
  const AppLogo({this.size = 48, super.key});
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/branding/interngo_logo.png',
    width: size,
    height: size,
    fit: BoxFit.contain,
    semanticLabel: 'Logo InternGo',
  );
}
