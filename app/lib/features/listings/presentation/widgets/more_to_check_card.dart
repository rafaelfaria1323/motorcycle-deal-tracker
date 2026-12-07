import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/di/injection.dart';
import '../../../../core/auth/session_cubit.dart';
import '../../../../core/localization/localizations.dart';
import '../../../../core/widgets/section_card.dart';
import '../../domain/entities/dealer_reliability.dart';
import '../../domain/entities/listing.dart';
import '../../domain/repositories/dealer_repository.dart';
import '../dealer_text.dart';
import '../photo_exam_text.dart';
import '../photo_hints_text.dart';
import '../recall_text.dart';
import 'dealer_row.dart';
import 'photo_hints_row.dart';
import 'recalls_card.dart';

/// "Mais a verificar" on Avaliação (N.217): what else is known about this
/// bike and its seller, one line each, opening a sheet or a page: the EU
/// recalls that can cover its year (N.215), what the photos may show (P.2)
/// and the dealer (N.72). Each line only when it has something to say; the
/// card only when one has. None of it is part of a score.
class const MoreToCheckCard({required final Listing listing, super.key})
    extends StatefulWidget {
  @override
  State<MoreToCheckCard> createState() => _MoreToCheckCardState();
}

class _MoreToCheckCardState extends State<MoreToCheckCard> {
  /// The dealer's figures: null for private sellers, while loading or on
  /// any error, so its line waits or stays away.
  late final Future<DealerReliability?> _dealer = switch (dealerLookupName(
    widget.listing,
  )) {
    final name? =>
      getIt<DealerRepository>().getByName(name).catchError((Object _) => null),
    null => Future<DealerReliability?>.value(),
  };

  /// The answer to a request for every photo made on this page.
  PhotoExam? _answer;

  @override
  Widget build(BuildContext context) {
    final listing = widget.listing;
    final language = context.language;
    final recalls = recallLines(
      listing.recalls,
      applying: true,
      language: language,
    );
    return BlocBuilder<SessionCubit, SessionState>(
      bloc: getIt<SessionCubit>(),
      builder: (context, session) => FutureBuilder<DealerReliability?>(
        future: _dealer,
        builder: (context, snapshot) {
          var exam = _answer ?? photoExamOf(listing);
          // Only accounts can ask; anonymous visitors see the hints alone.
          if (exam == .available && !session.signedIn) exam = PhotoExam.none;
          final photos =
              photoHintsRowLine(
                photoHintLines(listing, language: language),
                exam,
                language: language,
              ) !=
              null;
          final dealer = snapshot.data;
          final name = dealerLookupName(listing);
          final rows = [
            if (recalls.isNotEmpty)
              RecallsRow(lines: recalls, kind: RecallsKind.applying),
            if (photos)
              PhotoHintsRow(
                listing: listing,
                exam: exam,
                signedIn: session.signedIn,
                onAnswer: (answer) {
                  if (mounted) setState(() => _answer = answer);
                },
              ),
            if (dealer != null && name != null)
              DealerRow(dealer: dealer, name: name),
          ];
          if (rows.isEmpty) return const SizedBox.shrink();
          return SectionCard(
            title: context.strings.moreToCheckTitle,
            children: rows,
          );
        },
      ),
    );
  }
}
