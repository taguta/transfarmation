import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/iot_providers.dart';
import '../../domain/entities/sensor_node.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_theme.dart';

class ScanSensorDialog extends ConsumerStatefulWidget {
  const ScanSensorDialog({super.key});

  @override
  ConsumerState<ScanSensorDialog> createState() => _ScanSensorDialogState();
}

class _ScanSensorDialogState extends ConsumerState<ScanSensorDialog> {
  final bool _isScanning = false;
  bool _isSaving = false;
  SensorNode? _discoveredNode;

  // Bluetooth pairing is not built yet. This dialog used to invent a sensor
  // with a random id and save it, which put fake devices in the farmer's
  // records; it now says pairing is not available.

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom, left: 24, right: 24, top: 24,),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Add Hardware Node', style: AppTextStyles.h2),
          const SizedBox(height: 24),
          
          if (_isScanning) ...[
            const Center(child: CircularProgressIndicator()),
            const SizedBox(height: 16),
            const Center(child: Text('Scanning for Bluetooth devices in range...')),
          ] else if (_discoveredNode == null) ...[
            const Center(
              child: Text(
                'Pairing sensors over Bluetooth is not available yet.',
                textAlign: TextAlign.center,
              ),
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.bluetooth_connected_rounded, color: AppColors.primary, size: 32),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_discoveredNode!.id, style: AppTextStyles.labelLg.copyWith(color: AppColors.primary)),
                        Text('Detected as ${_discoveredNode!.type}', style: AppTextStyles.bodySm),
                      ],
                    ),
                  )
                ],
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _isSaving ? null : () async {
                setState(() => _isSaving = true);
                await ref.read(iotRepositoryProvider).saveSensor(_discoveredNode!);
                ref.invalidate(sensorsProvider);
                if (mounted) Navigator.pop(context);
              },
              child: _isSaving ? const CircularProgressIndicator() : const Text('Pair & Save'),
            )
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
