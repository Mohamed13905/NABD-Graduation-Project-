import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/brand.dart';
import '../core/widgets/nabd_logo.dart';

/// Shown while storage opens. It needs no settings, so it always has NABD's own colours.
class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) => AnnotatedRegion(
    value: SystemUiOverlayStyle.light,
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: Brand.nabd.primary,
        child: Center(
          child: TweenAnimationBuilder(
            tween: Tween(begin: 0.0, end: 1.0),
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeOut,
            builder: (_, t, child) => Opacity(
              opacity: t,
              child: Transform.scale(scale: 0.9 + 0.1 * t, child: child),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 14,
              children: [
                const NabdLogo(size: 84, color: Colors.white),
                Text(
                  'NABD',
                  textScaler: TextScaler.noScaling,
                  style: GoogleFonts.poppins(fontSize: 44, fontWeight: FontWeight.w500, letterSpacing: 1, color: Colors.white),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
