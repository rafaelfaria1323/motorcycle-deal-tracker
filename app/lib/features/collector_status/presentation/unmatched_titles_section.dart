import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../app/di/injection.dart';
import '../../../core/localization/localizations.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/show_message.dart';
import '../../listings/domain/entities/catalog_model.dart';
import '../../listings/domain/repositories/catalog_repository.dart';
import '../data/unmatched_titles_repository.dart';
import '../domain/unmatched_title.dart';
import 'unmatched_title_text.dart';

/// "Títulos não reconhecidos" (admins, N.231): the most common first words
/// of the ads no model recognised, each with the model it looks like; a
/// tap adds the words to that model's other names, so the next collection
/// matches its ads.
class const UnmatchedTitlesSection({super.key}) extends StatefulWidget {
  @override
  State<UnmatchedTitlesSection> createState() => _UnmatchedTitlesSectionState();
}

class _UnmatchedTitlesSectionState extends State<UnmatchedTitlesSection> {
  late final Future<(List<UnmatchedTitle>, List<CatalogModel>)?> _data =
      (
        getIt<UnmatchedTitlesRepository>().get(),
        getIt<CatalogRepository>().getModels(),
      ).wait.then<(List<UnmatchedTitle>, List<CatalogModel>)?>(
        (d) => d,
        onError: (Object _) => null,
      );

  /// The titles whose words were added in this visit.
  final _added = <UnmatchedTitle>{};

  /// The names added to each model in this visit, kept with the next ones.
  final _names = <String, List<String>>{};

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: context.strings.unmatchedTitlesTitle,
      footnote: context.strings.unmatchedTitlesNote,
      children: [
        FutureBuilder(
          future: _data,
          builder: (context, snapshot) {
            if (snapshot.connectionState != .done) {
              return BulletLine(context.strings.unmatchedTitlesReading);
            }
            final data = snapshot.data;
            if (data == null) {
              return BulletLine(context.strings.unmatchedTitlesFailed);
            }
            final (titles, catalog) = data;
            if (titles.isEmpty) {
              return BulletLine(
                context.strings.unmatchedTitlesNone,
                icon: Icons.check_circle_outline,
              );
            }
            return Column(
              children: [
                for (final title in titles)
                  _TitleTile(
                    title: title,
                    suggestion: closestModel(title, catalog),
                    added: _added.contains(title),
                    onAdd: (s) => unawaited(_add(title, s)),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Future<void> _add(UnmatchedTitle title, ModelSuggestion suggestion) async {
    final strings = context.strings;
    final language = context.language;
    final messenger = ScaffoldMessenger.of(context);
    final words = quotedWords(suggestion.words, language: language);
    final model = modelName(suggestion.model);
    final confirmed = await showAppSheet<bool>(
      context: context,
      builder: (context) => AppSheet(
        title: Text(strings.unmatchedAddTitle),
        content: Text(strings.unmatchedAddQuestion(words: words, model: model)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(strings.addName),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final target = suggestion.model;
    try {
      await getIt<CatalogRepository>().setDetails(
        target.id,
        engineCcMin: target.engineCcMin,
        engineCcMax: target.engineCcMax,
        aliases: [...target.aliases, ...?_names[target.id], suggestion.words],
      );
      (_names[target.id] ??= []).add(suggestion.words);
      if (!mounted) return;
      setState(() => _added.add(title));
      showMessage(
        messenger,
        strings.unmatchedNameAdded(words: words, model: model),
      );
    } on Object catch (e) {
      debugPrint('Could not add the name: $e');
      showMessage(messenger, strings.couldNotAddName);
    }
  }
}

class const _TitleTile({
  required final UnmatchedTitle title,
  required final ModelSuggestion? suggestion,
  required final bool added,
  required final void Function(ModelSuggestion) onAdd,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = suggestion;
    final canAdd = s != null && !s.exact && !added;
    final lines = [
      ...unmatchedTitleLines(title, s, language: context.language),
      if (added) context.strings.unmatchedNameAddedLine,
    ];
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        canAdd ? Icons.add_link : Icons.label_outline,
        color: canAdd ? scheme.primary : scheme.onSurfaceVariant,
      ),
      title: Text(quotedWords(title.title, language: context.language)),
      subtitle: Text(lines.join('\n')),
      trailing: canAdd ? const Icon(Icons.chevron_right) : null,
      onTap: canAdd ? () => onAdd(s) : null,
    );
  }
}
