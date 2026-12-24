import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/article_dtos.dart';
import '../../../core/contracts/clinic_dtos.dart';
import '../../../core/contracts/json.dart';
import '../../../core/error/api_failure.dart';
import '../../../core/files/picked_file.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/session/session_manager.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_dropdown.dart';
import '../../../core/widgets/auto_text.dart';
import '../../../core/widgets/discard_guard.dart';
import '../../../core/widgets/forms.dart';
import '../../../core/widgets/load_view.dart';
import '../../../core/widgets/submit_cubit.dart';
import '../../clinic/data/catalogue_repository.dart';
import '../data/article_repository.dart';
import 'article_widgets.dart';

/// The articles this doctor wrote, to change or delete.
class MyArticlesPage extends StatelessWidget {
  const MyArticlesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final articles = context.read<ArticleRepository>();
    final catalogue = context.read<CatalogueRepository>();
    final me = context.read<SessionManager>().user.value?.doctorId;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.myArticles)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('/doctor/articles/new'),
        icon: const Icon(Icons.edit_outlined),
        label: Text(l10n.writeArticle),
      ),
      body: SafeArea(
        child: LoadView<(List<ArticleDto>, List<SpecialtyDto>)>(
          load: () async => (await articles.list(), await catalogue.specialties()),
          refresh: articles.changes,
          builder: (context, data, reload) {
            final mine = [...data.$1.where((a) => a.authorDoctorId == me)];
            return RefreshIndicator(
              onRefresh: reload,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                children: [
                  if (mine.isEmpty) Text(l10n.noArticlesYours, style: TextStyle(color: context.nabd.muted)),
                  for (final a in mine)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: ArticleCard(a, topic: topicOf(a.specialtyKey, data.$2, l10n), path: '/doctor/articles/${a.id}'),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Writes a new article, or changes the one with [id].
class ArticleFormPage extends StatelessWidget {
  const ArticleFormPage({super.key, this.id});

  final String? id;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final articles = context.read<ArticleRepository>();
    final catalogue = context.read<CatalogueRepository>();
    return Scaffold(
      appBar: AppBar(
        title: Text(id == null ? l10n.writeArticle : l10n.editArticle, overflow: TextOverflow.ellipsis),
        actions: [
          if (id case final id?)
            IconButton(
              tooltip: l10n.deleteArticle,
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => BlocProvider(create: (_) => SubmitCubit(), child: _DeleteDialog(id)),
              ),
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: SafeArea(
        child: LoadView<(ArticleDto?, List<SpecialtyDto>)>(
          load: () async => (id == null ? null : await articles.get(id!), await catalogue.specialties()),
          builder: (context, data, _) => BlocProvider(
            create: (_) => SubmitCubit(),
            child: _ArticleForm(data.$1, specialties: data.$2),
          ),
        ),
      ),
    );
  }
}

class _DeleteDialog extends StatelessWidget {
  const _DeleteDialog(this.id);

  final String id;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final submit = context.watch<SubmitCubit>().state;
    return AlertDialog(
      scrollable: true,
      title: Text(l10n.deleteArticleQuestion),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.deleteArticleBody),
          if (submit.failure case final failure?) ...[const SizedBox(height: 12), ErrorNote(failure)],
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
        FilledButton(
          onPressed: submit.busy
              ? null
              : () async {
                  final articles = context.read<ArticleRepository>();
                  final router = GoRouter.of(context);
                  if (!await context.read<SubmitCubit>().run(() => articles.delete(id)) || !context.mounted) return;
                  Navigator.pop(context);
                  router.go('/doctor/articles');
                },
          child: Text(l10n.delete),
        ),
      ],
    );
  }
}

/// What to show in the English and Arabic fields. An article written in one language is stored in both,
/// so the copy is left out: otherwise changing one would leave an old text in the other.
LocalizedText writtenIn(LocalizedText text) => text.en != text.ar
    ? text
    : directionOf(text.en) == TextDirection.rtl
    ? LocalizedText(en: '', ar: text.ar)
    : LocalizedText(en: text.en, ar: '');

class _ArticleForm extends StatefulWidget {
  const _ArticleForm(this.old, {required this.specialties});

  final ArticleDto? old;
  final List<SpecialtyDto> specialties;

  @override
  State<_ArticleForm> createState() => _ArticleFormState();
}

class _ArticleFormState extends State<_ArticleForm> {
  static const _empty = LocalizedText(en: '', ar: '');

  final _form = GlobalKey<FormState>();
  late final _old = widget.old;
  late final _oldTitle = _old == null ? _empty : writtenIn(_old.title);
  late final _oldBody = _old == null ? _empty : writtenIn(_old.body);
  late final _titleEn = TextEditingController(text: _oldTitle.en);
  late final _titleAr = TextEditingController(text: _oldTitle.ar);
  late final _bodyEn = TextEditingController(text: _oldBody.en);
  late final _bodyAr = TextEditingController(text: _oldBody.ar);

  /// Doctors write about their own specialties. An empty key is preventive care.
  late final _keys = ['', ...?context.read<SessionManager>().user.value?.specialtyKeys];
  late final _oldTopic = _old == null
      ? _keys.last
      : _keys.contains(_old.specialtyKey)
      ? _old.specialtyKey!
      : '';
  late String _topic = _oldTopic;
  PickedFile? _cover;

  @override
  void dispose() {
    for (final c in [_titleEn, _titleAr, _bodyEn, _bodyAr]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _isDirty =>
      _cover != null ||
      _topic != _oldTopic ||
      _titleEn.text != _oldTitle.en ||
      _titleAr.text != _oldTitle.ar ||
      _bodyEn.text != _oldBody.en ||
      _bodyAr.text != _oldBody.ar;

  Future<void> _chooseCover() async {
    try {
      final file = await context.read<FileChooser>().pick(FileSourceKind.cover);
      if (file == null || !mounted) return;
      if (file.bytes.length > ArticleRepository.maxCoverBytes) {
        throw const ApiFailure(FailureKind.validation, code: 'article.cover_size');
      }
      setState(() => _cover = file);
    } on ApiFailure catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message(L10n.of(context)))));
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final articles = context.read<ArticleRepository>();
    final messenger = ScaffoldMessenger.of(context);
    final done = L10n.of(context).articlePublished;
    final isSaved = await context.read<SubmitCubit>().run(
      () => articles.save(
        id: _old?.id,
        specialtyKey: _topic.isEmpty ? null : _topic,
        title: LocalizedText(en: _titleEn.text.trim(), ar: _titleAr.text.trim()),
        body: LocalizedText(en: _bodyEn.text.trim(), ar: _bodyAr.text.trim()),
        cover: _cover,
      ),
    );
    if (!isSaved || !mounted) return;
    messenger.showSnackBar(SnackBar(content: Text(done)));
    context.go('/doctor/articles');
  }

  /// One language is enough, and readers of the other one see it too.
  Widget _field(String label, TextEditingController text, TextEditingController other, TextDirection direction, {required bool isBody}) =>
      LabeledField(
        label: label,
        child: TextFormField(
          controller: text,
          textDirection: direction,
          maxLength: isBody ? ArticleRepository.maxBodyLength : 200,
          minLines: isBody ? 5 : 1,
          maxLines: isBody ? 14 : 2,
          decoration: const InputDecoration(counterText: ''),
          validator: (v) => v!.trim().isEmpty && other.text.trim().isEmpty ? L10n.of(context).fieldNeeded : null,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return DiscardGuard(
      isDirty: () => _isDirty,
      child: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              Text(l10n.articleLanguages, style: TextStyle(color: context.nabd.muted)),
              AppDropdown<String>(
                label: l10n.articleTopic,
                value: _topic,
                items: _keys,
                itemLabel: (key) => topicOf(key.isEmpty ? null : key, widget.specialties, l10n),
                onChanged: (key) => _topic = key!,
              ),
              _field(l10n.titleArabic, _titleAr, _titleEn, TextDirection.rtl, isBody: false),
              _field(l10n.bodyArabic, _bodyAr, _bodyEn, TextDirection.rtl, isBody: true),
              _field(l10n.titleEnglish, _titleEn, _titleAr, TextDirection.ltr, isBody: false),
              _field(l10n.bodyEnglish, _bodyEn, _bodyAr, TextDirection.ltr, isBody: true),
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: _cover != null
                    ? Image.memory(_cover!.bytes, height: 160, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox(height: 160))
                    : _old == null
                    ? null
                    : ArticleCover(_old, height: 160),
              ),
              OutlinedButton.icon(onPressed: _chooseCover, icon: const Icon(Icons.image_outlined), label: Text(l10n.chooseCover)),
              SubmitButton(label: _old == null ? l10n.publish : l10n.save, onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}
