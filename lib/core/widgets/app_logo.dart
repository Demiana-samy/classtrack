import 'package:flutter/material.dart';

/// App logo. Wrapped in a [Hero] so it flies from Splash to Login.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 84, this.hero = true});

  final double size;
  final bool hero;

  @override
  Widget build(BuildContext context) {
    final logo = ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.28),
      child: Image.asset(
        'assets/images/logo.png',
        width: size,
        height: size,
        filterQuality: FilterQuality.high,
      ),
    );
    return hero ? Hero(tag: 'app-logo', child: logo) : logo;
  }
}
