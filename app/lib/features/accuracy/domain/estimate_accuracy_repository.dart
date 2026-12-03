import 'estimate_accuracy.dart';

abstract interface class EstimateAccuracyRepository {
  /// The latest months, newest first (readable without an account).
  Future<List<EstimateAccuracy>> months();
}
