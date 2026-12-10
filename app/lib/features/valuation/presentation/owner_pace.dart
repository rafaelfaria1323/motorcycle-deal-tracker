import '../../../app/di/injection.dart';
import 'cubit/owned_bikes_cubit.dart';
import 'owned_bike_text.dart';

/// The account's measured km a year ([ownerPace], N.229) for the cost of
/// ownership; null for an anonymous session, no bike with a pace yet, or
/// when the bikes can't be read (the typed km a year then counts).
Future<int?> loadOwnerPace() async {
  if (!getIt.isRegistered<OwnedBikesCubit>()) return null;
  final cubit = getIt<OwnedBikesCubit>();
  final status = cubit.state.status;
  if (status == .initial) {
    await cubit.load();
  } else if (status == .loading) {
    await cubit.stream.firstWhere((s) => s.status != .loading);
  }
  return ownerPace(cubit.state.bikes);
}
