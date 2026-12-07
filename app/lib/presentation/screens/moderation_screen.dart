import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/geo_utils.dart';
import '../../domain/models/camera.dart';
import '../../state/camera_providers.dart';
import 'suggest_camera_screen.dart';

class ModerationScreen extends ConsumerWidget {
  const ModerationScreen({super.key});

  Future<void> _runAction(
    BuildContext context,
    Future<void> Function() action, {
    required String successMessage,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      messenger.showSnackBar(SnackBar(content: Text(successMessage)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  Future<void> _rejectWithReason(
    BuildContext context,
    WidgetRef ref,
    Camera camera,
  ) async {
    final ctrl = TextEditingController();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rechazar sugerencia'),
        content: TextField(
          controller: ctrl,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Motivo (opcional)',
            hintText: 'Ej. Duplicada o ubicación incorrecta',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.semaforoRed,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Rechazar'),
          ),
        ],
      ),
    );

    final reason = ctrl.text.trim().isEmpty ? null : ctrl.text.trim();
    ctrl.dispose();

    if (confirm == true && context.mounted) {
      await _runAction(
        context,
        () => ref.read(camerasControllerProvider.notifier).rejectPending(
              camera.id,
              reason: reason,
            ),
        successMessage: 'Sugerencia rechazada.',
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(camerasControllerProvider);
    final pending = state.pendingCameras;
    final approved = state.approvedCameras;

    return Scaffold(
      appBar: AppBar(
        title: Text('Moderación (${pending.length} pendientes)'),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: () =>
                ref.read(camerasControllerProvider.notifier).syncNow(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: pending.isEmpty
          ? const Center(
              child: Text(
                'No hay cámaras pendientes de revisión.',
                style: TextStyle(color: Colors.white70),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: pending.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final cam = pending[index];
                final nearest = GeoUtils.findNearest(cam.latLng, approved);

                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: cam.type.color,
                              child: Icon(
                                cam.type.icon,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    cam.address,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    '${cam.locality}, ${cam.province} · ${cam.type.label}',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: Colors.white70,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 150,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: FlutterMap(
                              options: MapOptions(
                                initialCenter: cam.latLng,
                                initialZoom: 15.5,
                                interactionOptions: const InteractionOptions(
                                  flags: InteractiveFlag.none,
                                ),
                              ),
                              children: [
                                TileLayer(
                                  urlTemplate:
                                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                  userAgentPackageName: 'ar.mapacamaras.app',
                                ),
                                MarkerLayer(
                                  markers: [
                                    Marker(
                                      point: cam.latLng,
                                      width: 34,
                                      height: 34,
                                      child: Icon(
                                        Icons.location_pin,
                                        color: cam.type.color,
                                        size: 34,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (nearest != null)
                          Text(
                            'Cámara aprobada más cercana: ${nearest.camera.address} '
                            '(${nearest.distanceMeters.toStringAsFixed(0)} m)',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: nearest.distanceMeters <= 35
                                  ? AppColors.radarAmber
                                  : Colors.white70,
                              fontWeight: nearest.distanceMeters <= 35
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                            ),
                          ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.icon(
                              onPressed: () => _runAction(
                                context,
                                () => ref
                                    .read(camerasControllerProvider.notifier)
                                    .approvePending(cam),
                                successMessage: 'Cámara aprobada y publicada.',
                              ),
                              icon: const Icon(Icons.check, size: 18),
                              label: const Text('Aprobar'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        SuggestCameraScreen(initialCamera: cam),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              label: const Text('Editar y aprobar'),
                            ),
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.semaforoRed,
                              ),
                              onPressed: () =>
                                  _rejectWithReason(context, ref, cam),
                              icon: const Icon(Icons.close, size: 18),
                              label: const Text('Rechazar'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
