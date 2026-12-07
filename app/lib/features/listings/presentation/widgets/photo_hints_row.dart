import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/router/app_routes.dart';
import '../../../../core/localization/localizations.dart';
import '../../../../core/widgets/tool_row.dart';
import '../../domain/entities/listing.dart';
import '../../domain/repositories/photo_exams_repository.dart';
import '../photo_exam_text.dart';
import '../photo_hints_text.dart';
import '../photo_viewer_args.dart';

/// What the image model may have seen in the listing's photos (P.2), as one
/// line that opens them in a sheet (N.217): each hint opens its photo, so
/// the person judges it, and a signed-in account can ask for every photo
/// to be examined, not only the first ones (P.4), or join a request
/// already waiting, to be told too when it is done. [exam] is where that
/// stands for this viewer ([PhotoExam.none] for anonymous visitors when it
/// is only available); [onAnswer] keeps a request's answer for the line.
/// Nothing when there is neither; never part of a score.
class const PhotoHintsRow({
  required final Listing listing,
  required final PhotoExam exam,
  required final bool signedIn,
  required final ValueChanged<PhotoExam> onAnswer,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final lines = photoHintLines(listing, language: context.language);
    final line = photoHintsRowLine(lines, exam, language: context.language);
    if (line == null) return const SizedBox.shrink();
    final strings = context.strings;
    return ToolRow(
      icon: Icons.photo_outlined,
      title: strings.photoHintsTitle,
      subtitle: Text(line),
      onTap: () => unawaited(
        showToolSheet(
          context,
          title: strings.photoHintsTitle,
          footnote: lines.isEmpty ? null : strings.photoHintsNote,
          builder: (_) => _PhotoHints(
            listing: listing,
            exam: exam,
            signedIn: signedIn,
            onAnswer: onAnswer,
          ),
        ),
      ),
    );
  }
}

/// The sheet: the hints, each opening its photo, then the examination of
/// every photo.
class const _PhotoHints({
  required final Listing listing,
  required final PhotoExam exam,
  required final bool signedIn,
  required final ValueChanged<PhotoExam> onAnswer,
}) extends StatefulWidget {
  @override
  State<_PhotoHints> createState() => _PhotoHintsState();
}

class _PhotoHintsState extends State<_PhotoHints> {
  // The answer to a request made in this sheet.
  PhotoExam? _answer;
  var _busy = false;

  Future<void> _request() async {
    final messenger = ScaffoldMessenger.of(context);
    final strings = context.strings;
    setState(() => _busy = true);
    try {
      final at = await getIt<PhotoExamsRepository>().request(widget.listing.id);
      // Null: every photo already was examined.
      final answer = at == null ? PhotoExam.done : PhotoExam.requested;
      widget.onAnswer(answer);
      if (mounted) setState(() => _answer = answer);
    } on PhotoExamLimit {
      messenger.showSnackBar(SnackBar(content: Text(strings.photoExamLimit)));
    } on Object {
      messenger.showSnackBar(SnackBar(content: Text(strings.photoExamFailed)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Closes the sheet, then opens the photo, so the photo is on top.
  void _openPhoto(int photo) {
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    unawaited(
      router.push(
        AppRoutes.listingPhotos(widget.listing.id),
        extra: PhotoViewerArgs(
          images: widget.listing.images,
          index: photo,
        ).toExtra(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final lines = photoHintLines(widget.listing, language: context.language);
    final exam = _answer ?? widget.exam;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final line in lines)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.photo_outlined),
            title: Text(line.label),
            subtitle: Text(line.photoLabel),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _openPhoto(line.photo),
          ),
        if (lines.isNotEmpty && exam != .none) const SizedBox(height: 8),
        switch (exam) {
          PhotoExam.none => const SizedBox.shrink(),
          PhotoExam.available => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(strings.photoExamAvailable),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _busy ? null : _request,
                icon: const Icon(Icons.photo_library_outlined),
                label: Text(strings.photoExamAction),
              ),
            ],
          ),
          // Asked in this sheet: this account is told when it is done.
          PhotoExam.requested when _answer != null => Text(
            strings.photoExamRequested,
          ),
          // Asked before, maybe by another account: asking again joins the
          // request, so this account is told too.
          PhotoExam.requested => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(strings.photoExamWaiting),
              if (widget.signedIn) ...[
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: _busy ? null : _request,
                  icon: const Icon(Icons.notifications_outlined),
                  label: Text(strings.photoExamNotifyMe),
                ),
              ],
            ],
          ),
          PhotoExam.done => Text(strings.photoExamDone),
        },
      ],
    );
  }
}
