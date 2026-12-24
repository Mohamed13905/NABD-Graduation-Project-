import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/preference_actions.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/storage/local_store.dart';
import '../../../core/theme/app_theme.dart';

/// Three pages that introduce the app, shown once.
class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key});

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  final _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _show(int page) => _pages.animateToPage(page, duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);

  Future<void> _finish() async {
    await context.read<LocalStore>().setWelcomeSeen();
    // The router goes on to the clinic choice when none is chosen yet.
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final pages = [
      (l10n.welcomeDoctorTitle, l10n.welcomeDoctorBody, const _DoctorPicture()),
      (l10n.welcomeBookTitle, l10n.welcomeBookBody, const _BookingPicture()),
      (l10n.welcomeCareTitle, l10n.welcomeCareBody, const _CarePicture()),
    ];
    final isLast = _page == pages.length - 1;
    return Scaffold(
      backgroundColor: context.colors.surface,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: Row(
                    children: [
                      const LanguageButton(),
                      const Spacer(),
                      TextButton(onPressed: _finish, child: Text(l10n.skip)),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView(
                    controller: _pages,
                    onPageChanged: (page) => setState(() => _page = page),
                    children: [for (final (title, body, picture) in pages) _Page(title: title, body: body, picture: picture)],
                  ),
                ),
                Semantics(
                  label: '${_page + 1} / ${pages.length}',
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < pages.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: i == _page ? 24 : 8,
                          height: 8,
                          decoration: ShapeDecoration(
                            color: i == _page ? context.nabd.accent : context.colors.primaryContainer,
                            shape: const StadiumBorder(),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(32, 20, 32, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 10,
                    children: [
                      FilledButton(onPressed: isLast ? _finish : () => _show(_page + 1), child: Text(isLast ? l10n.getStarted : l10n.next)),
                      // It keeps its place on the first page, so the main button does not move.
                      Visibility.maintain(
                        visible: _page > 0,
                        child: OutlinedButton(onPressed: _page > 0 ? () => _show(_page - 1) : null, child: Text(l10n.back)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Page extends StatelessWidget {
  const _Page({required this.title, required this.body, required this.picture});

  final String title;
  final String body;
  final Widget picture;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: box.maxHeight),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ExcludeSemantics(
              child: SizedBox(
                height: (box.maxHeight * 0.55).clamp(120, 300),
                child: FittedBox(child: SizedBox(width: 280, height: 260, child: picture)),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              title,
              textAlign: TextAlign.center,
              style: context.text.headlineMedium!.copyWith(color: context.nabd.accent, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 10),
            Text(body, textAlign: TextAlign.center, style: context.text.bodyLarge),
          ],
        ),
      ),
    ),
  );
}

/// A phone outline that holds part of a picture.
class _Phone extends StatelessWidget {
  const _Phone({required this.child, this.angle = 0});

  final Widget child;
  final double angle;

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: angle,
    child: Container(
      width: 136,
      height: 230,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: context.colors.onSurface, width: 7),
      ),
      child: child,
    ),
  );
}

class _Tile extends StatelessWidget {
  const _Tile(this.icon, {this.size = 64, this.isStrong = false, this.isRound = false});

  final IconData icon;
  final double size;
  final bool isStrong;
  final bool isRound;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: isStrong ? context.colors.primary : context.colors.primaryContainer,
      borderRadius: BorderRadius.circular(isRound ? size / 2 : 16),
    ),
    child: Icon(icon, size: size * 0.55, color: isStrong ? context.colors.onPrimary : context.colors.onPrimaryContainer),
  );
}

class _Lines extends StatelessWidget {
  const _Lines(this.count);

  final int count;

  @override
  Widget build(BuildContext context) => Column(
    spacing: 8,
    children: [
      for (var i = 0; i < count; i++)
        FractionallySizedBox(
          widthFactor: i == count - 1 ? 0.6 : 1,
          child: Container(
            height: 7,
            decoration: ShapeDecoration(color: context.colors.primaryContainer, shape: const StadiumBorder()),
          ),
        ),
    ],
  );
}

class _DoctorPicture extends StatelessWidget {
  const _DoctorPicture();

  @override
  Widget build(BuildContext context) => const Stack(
    children: [
      Positioned(
        left: 20,
        top: 15,
        child: _Phone(
          child: Column(
            spacing: 16,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [_Tile(Icons.person, size: 72, isRound: true), _Lines(3), Icon(Icons.badge_outlined, size: 32)],
          ),
        ),
      ),
      Positioned(right: 16, top: 24, child: _Tile(Icons.favorite, size: 52)),
      Positioned(right: 20, top: 100, child: _Tile(Icons.medical_services, size: 100, isStrong: true)),
    ],
  );
}

class _BookingPicture extends StatelessWidget {
  const _BookingPicture();

  @override
  Widget build(BuildContext context) => const Stack(
    children: [
      Positioned(
        left: 72,
        top: 15,
        child: _Phone(
          angle: -0.09,
          child: Column(
            spacing: 18,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [_Tile(Icons.calendar_month, size: 72), _Lines(4)],
          ),
        ),
      ),
      Positioned(right: 18, top: 24, child: _Tile(Icons.person, size: 70)),
      Positioned(left: 18, bottom: 22, child: _Tile(Icons.event_available, size: 92, isStrong: true)),
    ],
  );
}

class _CarePicture extends StatelessWidget {
  const _CarePicture();

  @override
  Widget build(BuildContext context) => const Stack(
    children: [
      Positioned(
        right: 20,
        top: 15,
        child: _Phone(
          angle: 0.05,
          child: Column(
            spacing: 18,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [_Tile(Icons.auto_awesome, size: 64, isRound: true), _Lines(5)],
          ),
        ),
      ),
      Positioned(left: 24, top: 40, child: _Tile(Icons.assignment, size: 76)),
      Positioned(left: 60, bottom: 20, child: _Tile(Icons.verified_user, size: 92, isStrong: true)),
    ],
  );
}
