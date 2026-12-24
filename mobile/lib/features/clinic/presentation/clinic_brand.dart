import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../clinic_cubit.dart';

/// The clinic's logo and name on one line, or the NABD mark until a clinic is known.
class ClinicBrand extends StatelessWidget {
  const ClinicBrand({super.key, this.size = 32});

  final double size;

  @override
  Widget build(BuildContext context) {
    final clinic = context.watch<ClinicCubit>().state;
    final l10n = L10n.of(context);
    return Row(
      children: [
        ClinicLogo(url: clinic?.logoUrl, size: size),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            clinic?.name.of(l10n.localeName) ?? l10n.appName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.titleLarge,
          ),
        ),
      ],
    );
  }
}

class ClinicLogo extends StatelessWidget {
  const ClinicLogo({super.key, required this.url, this.size = 32});

  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final mark = ColoredBox(
      color: context.colors.primary,
      child: Icon(Icons.monitor_heart_outlined, size: size * 0.6, color: context.colors.onPrimary),
    );
    return ExcludeSemantics(
      child: ClipOval(
        child: SizedBox.square(
          dimension: size,
          child: url == null
              ? mark
              : ColoredBox(
                  color: Colors.white,
                  child: Image.network(url!, fit: BoxFit.cover, errorBuilder: (_, _, _) => mark),
                ),
        ),
      ),
    );
  }
}
