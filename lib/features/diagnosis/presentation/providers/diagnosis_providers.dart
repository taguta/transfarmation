import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/diagnosis.dart';
import '../../../../core/providers/data_providers.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../../core/providers/value_state.dart';

class DiagnosisNotifier extends AsyncNotifier<List<DiagnosisResult>> {
  @override
  Future<List<DiagnosisResult>> build() async {
    ref.watch(syncTickProvider);
    final repo = ref.watch(diagnosisRepositoryImplProvider);
    return repo.getDiagnosisHistory(ref.watch(activeFarmerIdProvider));
  }

  Future<void> addResult(DiagnosisResult result) async {
    final repo = ref.read(diagnosisRepositoryImplProvider);
    await repo.saveDiagnosis(result);
    if (ref.mounted) ref.invalidateSelf();
  }

  Future<void> escalate(DiagnosisResult result) async {
    await ref.read(diagnosisRepositoryImplProvider).escalate(result);
    if (ref.mounted) ref.invalidateSelf();
  }
}

final diagnosisHistoryProvider =
    AsyncNotifierProvider<DiagnosisNotifier, List<DiagnosisResult>>(DiagnosisNotifier.new);

/// Loading state for new diagnosis
final diagnosisLoadingProvider = valueStateProvider<bool>(false);
