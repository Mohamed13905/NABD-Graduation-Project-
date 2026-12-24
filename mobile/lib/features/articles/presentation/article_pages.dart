import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/article_dtos.dart';
import '../../../core/contracts/clinic_dtos.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/auto_text.dart';
import '../../../core/widgets/load_view.dart';
import '../../clinic/data/catalogue_repository.dart';
import '../data/article_repository.dart';
import 'article_widgets.dart';

typedef _Articles = ({List<ArticleDto> articles, List<SpecialtyDto> specialties});

/// All articles, by topic.
class ArticlesPage extends StatefulWidget {
  const ArticlesPage({super.key});

  @override
  State<ArticlesPage> createState() => _ArticlesPageState();
}

class _ArticlesPageState extends State<ArticlesPage> {
  /// The chosen topic in a record, because a null key is a topic too. No record means all.
  (String?,)? _topic;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final articles = context.read<ArticleRepository>();
    final catalogue = context.read<CatalogueRepository>();
    return Scaffold(
      appBar: AppBar(title: Text(l10n.articlesTitle)),
      body: SafeArea(
        child: LoadView<_Articles>(
          load: () async {
            final [list as List<ArticleDto>, specialties as List<SpecialtyDto>] = await Future.wait<Object>([
              articles.list(),
              catalogue.specialties(),
            ]);
            return (articles: list, specialties: specialties);
          },
          builder: (context, data, reload) => RefreshIndicator(
            onRefresh: reload,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                if (data.articles.isEmpty)
                  Text(l10n.noArticles, style: TextStyle(color: context.nabd.muted))
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final topic in [
                        null,
                        ...{for (final a in data.articles) (a.specialtyKey,)},
                      ])
                        ChoiceChip(
                          label: Text(topic == null ? l10n.filterAll : topicOf(topic.$1, data.specialties, l10n)),
                          selected: _topic == topic,
                          onSelected: (_) => setState(() => _topic = topic),
                        ),
                    ],
                  ),
                for (final a in data.articles)
                  if (_topic == null || _topic == (a.specialtyKey,))
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: ArticleCard(a, topic: topicOf(a.specialtyKey, data.specialties, l10n)),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ArticlePage extends StatelessWidget {
  const ArticlePage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final articles = context.read<ArticleRepository>();
    return Scaffold(
      appBar: AppBar(title: Text(l10n.articlesTitle)),
      body: SafeArea(
        child: LoadView<ArticleDto>(
          load: () => articles.get(id),
          builder: (context, article, _) => SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ArticleCover(article, height: 180),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 14,
                    children: [
                      AutoText(article.title.of(l10n.localeName), style: context.text.headlineSmall),
                      Text(articleFacts(context, article), style: TextStyle(color: context.nabd.muted)),
                      // Each paragraph follows its own language.
                      for (final part in article.body.of(l10n.localeName).split(RegExp(r'\r?\n(?:\r?\n)+')))
                        if (part.trim().isNotEmpty) AutoText(part.trim(), style: context.text.bodyLarge!.copyWith(height: 1.7)),
                      const Divider(),
                      Text(l10n.articleNote, style: context.text.bodySmall!.copyWith(color: context.nabd.muted)),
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
