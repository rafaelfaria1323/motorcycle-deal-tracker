import 'package:material_ui/material_ui.dart';

import '../../../../app/di/injection.dart';
import '../../../../core/localization/localizations.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../../core/widgets/show_message.dart';
import '../../domain/entities/listing.dart';
import '../../domain/entities/seller_message.dart';
import '../../domain/repositories/seller_messages_repository.dart';
import '../ai_message_text.dart';

/// Opens the sheet that has Gemini write one of Negociar's messages (N.225),
/// or the first message (N.226): the message, when there are several, and
/// its language are chosen first, and nothing is asked of
/// Gemini until "Escrever mensagem" is pressed.
Future<void> showSellerMessageSheet(
  BuildContext context, {
  required Listing listing,
  required List<SellerMessageChoice> choices,
  List<Listing> cheaper = const [],
}) => showAppSheet<void>(
  context: context,
  builder: (context) =>
      _SellerMessageSheet(listing: listing, choices: choices, cheaper: cheaper),
);

class const _SellerMessageSheet({
  required final Listing listing,
  required final List<SellerMessageChoice> choices,
  required final List<Listing> cheaper,
}) extends StatefulWidget {
  @override
  State<_SellerMessageSheet> createState() => _SellerMessageSheetState();
}

class _SellerMessageSheetState extends State<_SellerMessageSheet> {
  final _text = TextEditingController();
  var _choice = 0;
  MessageLanguage? _language;
  var _writing = false;
  var _written = false;
  SellerMessageFailure? _failure;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  /// A new choice clears what was written for the previous one.
  void _choose(VoidCallback change) => setState(() {
    change();
    _written = false;
    _failure = null;
    _text.clear();
  });

  Future<void> _write({bool again = false}) async {
    final appLanguage = context.language;
    final choice = widget.choices[_choice];
    final language = _language ?? messageLanguageOf(appLanguage);
    setState(() => _writing = true);
    String text;
    SellerMessageFailure? failure;
    try {
      text = await getIt<SellerMessagesRepository>().write(
        sellerMessageRequest(
          widget.listing,
          choice,
          language,
          cheaper: widget.cheaper,
        ),
        again: again,
      );
    } on SellerMessageError catch (error) {
      failure = error.reason;
      text = choice.fixed;
    }
    if (!mounted) return;
    setState(() {
      _writing = false;
      _written = true;
      _failure = failure;
      _text.text = text;
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final language = _language ?? messageLanguageOf(context.language);
    final failure = _failure;
    return AppSheet(
      title: Text(strings.sellerMessageTitle),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // One message (N.226) needs no choosing.
          if (widget.choices.length > 1) ...[
            Text(strings.sellerMessageWhich, style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (i, choice) in widget.choices.indexed)
                  ChoiceChip(
                    label: Text(choice.label),
                    selected: i == _choice,
                    onSelected: _writing
                        ? null
                        : (_) => _choose(() => _choice = i),
                  ),
              ],
            ),
            const SizedBox(height: 16),
          ],
          Text(
            strings.sellerMessageLanguage,
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final option in MessageLanguage.values)
                ChoiceChip(
                  label: Text(
                    messageLanguageName(option, app: context.language),
                  ),
                  selected: option == language,
                  onSelected: _writing
                      ? null
                      : (_) => _choose(() => _language = option),
                ),
            ],
          ),
          if (_written) ...[
            const SizedBox(height: 16),
            if (failure != null) ...[
              Text(
                sellerMessageFailureText(failure, language: context.language),
                style: muted,
              ),
              const SizedBox(height: 8),
            ],
            TextField(
              controller: _text,
              minLines: 4,
              maxLines: null,
              keyboardType: TextInputType.multiline,
              decoration: const InputDecoration(border: OutlineInputBorder()),
            ),
          ],
          const SizedBox(height: 12),
          Text(strings.sellerMessageNote, style: muted),
        ],
      ),
      actions: [
        if (_writing)
          FilledButton.icon(
            onPressed: null,
            icon: const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            label: Text(strings.sellerMessageWriting),
          )
        else if (!_written)
          FilledButton.icon(
            onPressed: _write,
            icon: const Icon(Icons.edit_note),
            label: Text(strings.sellerMessageWrite),
          )
        else ...[
          TextButton(
            onPressed: () => _write(again: true),
            child: Text(strings.sellerMessageAgain),
          ),
          FilledButton.icon(
            onPressed: () => copyMessage(context, _text.text),
            icon: const Icon(Icons.copy, size: 18),
            label: Text(strings.sellerMessageCopy),
          ),
        ],
      ],
    );
  }
}
