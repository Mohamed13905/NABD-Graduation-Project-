import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/contracts/article_dtos.dart';
import '../../../core/contracts/clinic_dtos.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/time/clinic_time.dart';
import '../../../core/widgets/auto_text.dart';
import '../../clinic/clinic_cubit.dart';

/// The specialty's name, or "Preventive care" for a general article.
String topicOf(String? key, List<SpecialtyDto> specialties, L10n l10n) =>
    key == null ? l10n.preventiveCare : specialties.where((s) => s.key == key).firstOrNull?.name.of(l10n.localeName) ?? key;

String articleFacts(BuildContext context, ArticleDto a) {
  final language = L10n.of(context).localeName;
  final clock = ClinicTime(context.watch<ClinicCubit>().state?.timeZoneId ?? '');
  return joinFacts([a.authorName.of(language), DateFormat('d MMMM y', language).format(clock.toClinic(a.publishedAt))]);
}

/// The cover image, or a coloured panel while there is none.
class ArticleCover extends StatelessWidget {
  const ArticleCover(this.article, {super.key, required this.height});

  final ArticleDto article;
  final double height;

  @override
  Widget build(BuildContext context) {
    final path = article.coverPath;
    return ExcludeSemantics(
      child: Container(
        height: height,
        width: double.infinity,
        decoration: BoxDecoration(gradient: context.brandGradient),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Icon(Icons.article_outlined, size: height * 0.4, color: context.colors.onPrimary.withValues(alpha: 0.8)),
            if (path != null)
              Image(
                // Demo data holds the image itself.
                image: path.startsWith('data:')
                    ? MemoryImage(UriData.parse(path).contentAsBytes())
                    : NetworkImage('${context.read<AppConfig>().apiBaseUrl}$path') as ImageProvider,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
          ],
        ),
      ),
    );
  }
}

/// Opens the article. [width] is for a row of cards.
class ArticleCard extends StatelessWidget {
  const ArticleCard(this.article, {super.key, required this.topic, this.width, this.path});

  final ArticleDto article;
  final String topic;
  final double? width;

  /// Where it leads. By default to the article for patients.
  final String? path;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.go(path ?? '/patient/articles/${article.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ArticleCover(article, height: 110),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 4,
                children: [
                  Text(topic, style: context.text.labelLarge!.copyWith(color: context.nabd.accent)),
                  Text(article.title.of(L10n.of(context).localeName), style: context.text.titleMedium),
                  Text(articleFacts(context, article), style: context.text.bodySmall!.copyWith(color: context.nabd.muted)),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
