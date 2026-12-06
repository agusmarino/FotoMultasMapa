import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/models/camera.dart';
import '../../domain/models/camera_report.dart';
import '../../state/camera_providers.dart';

class CameraDetailSheet extends ConsumerStatefulWidget {
  const CameraDetailSheet({super.key, required this.camera});

  final Camera camera;

  @override
  ConsumerState<CameraDetailSheet> createState() => _CameraDetailSheetState();
}

class _CameraDetailSheetState extends ConsumerState<CameraDetailSheet> {
  bool _confirming = false;
  late int _confirmations;

  @override
  void initState() {
    super.initState();
    _confirmations = widget.camera.confirmationsCount;
  }

  Future<void> _openExternalUrl(String url) async {
    final uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo abrir la aplicación externa.')),
      );
    }
  }

  Future<void> _confirmActive() async {
    setState(() => _confirming = true);
    try {
      final newCount = await ref
          .read(camerasControllerProvider.notifier)
          .confirmCamera(widget.camera.id);
      if (!mounted) return;
      if (newCount != null) {
        setState(() => _confirmations = newCount);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Confirmación registrada. ¡Gracias!')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Modo offline sin Supabase: conectate para enviar confirmaciones.',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al confirmar: $e')),
      );
    } finally {
      if (mounted) setState(() => _confirming = false);
    }
  }

  Future<void> _showReportDialog() async {
    var selectedType = CameraReportType.wrongSpeed;
    final commentCtrl = TextEditingController();
    final speedCtrl = TextEditingController();

    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: const Text('Reportar problema'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<CameraReportType>(
                      initialValue: selectedType,
                      decoration: const InputDecoration(labelText: 'Motivo'),
                      items: CameraReportType.values
                          .where((t) => t != CameraReportType.confirmActive)
                          .map(
                            (t) => DropdownMenuItem(
                              value: t,
                              child: Text(t.label),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() => selectedType = value);
                        }
                      },
                    ),
                    if (selectedType == CameraReportType.wrongSpeed) ...[
                      const SizedBox(height: 12),
                      TextField(
                        controller: speedCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Velocidad correcta (km/h)',
                          hintText: 'Ej. 60',
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextField(
                      controller: commentCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Comentario adicional (opcional)',
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('Enviar reporte'),
                ),
              ],
            );
          },
        );
      },
    );

    if (submitted != true || !mounted) {
      commentCtrl.dispose();
      speedCtrl.dispose();
      return;
    }

    try {
      await ref.read(camerasControllerProvider.notifier).reportCamera(
            CameraReport(
              cameraId: widget.camera.id,
              reportType: selectedType,
              comment: commentCtrl.text.trim().isEmpty
                  ? null
                  : commentCtrl.text.trim(),
              suggestedSpeedKmh: int.tryParse(speedCtrl.text.trim()),
            ),
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Reporte enviado para moderación.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    } finally {
      commentCtrl.dispose();
      speedCtrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cam = widget.camera;
    final gmapsUrl =
        'https://www.google.com/maps/search/?api=1&query=${cam.lat},${cam.lng}';
    final wazeUrl =
        'https://waze.com/ul?ll=${cam.lat},${cam.lng}&navigate=yes';

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: cam.type.color,
                    child: Icon(cam.type.icon, color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          cam.address,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${cam.locality}, ${cam.province}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (cam.maxSpeedKmh != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.semaforoRed,
                          width: 2.5,
                        ),
                        color: Colors.white,
                      ),
                      child: Text(
                        '${cam.maxSpeedKmh}',
                        style: const TextStyle(
                          color: Colors.black,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _InfoChip(label: cam.type.label, color: cam.type.color),
                  _InfoChip(
                    label: cam.status.label,
                    color: cam.status == CameraStatus.activa
                        ? AppColors.successGreen
                        : AppColors.otherSlate,
                  ),
                  if (cam.legacyId != null)
                    _InfoChip(
                      label: 'ID ${cam.legacyId}',
                      color: AppColors.accentBlue,
                    ),
                  if (!cam.isSynced)
                    const _InfoChip(
                      label: 'Pendiente de sincronizar',
                      color: AppColors.radarAmber,
                    ),
                ],
              ),
              const SizedBox(height: 14),
              _DetailRow(
                label: 'Sentido',
                value: cam.directionDetail?.isNotEmpty == true
                    ? cam.directionDetail!
                    : cam.direction.label,
              ),
              if (cam.department != null && cam.department!.isNotEmpty)
                _DetailRow(label: 'Partido / Depto.', value: cam.department!),
              if (cam.neighborhood != null && cam.neighborhood!.isNotEmpty)
                _DetailRow(label: 'Barrio / Zona', value: cam.neighborhood!),
              if (cam.route != null && cam.route!.isNotEmpty)
                _DetailRow(
                  label: 'Ruta',
                  value: cam.kilometer != null
                      ? '${cam.route} · km ${cam.kilometer}'
                      : cam.route!,
                ),
              _DetailRow(label: 'Fuente', value: cam.source),
              if (cam.equipmentSeries.isNotEmpty)
                _DetailRow(
                  label: 'Series de equipo',
                  value: cam.equipmentSeries.join(', '),
                ),
              if (cam.trafficLightCode != null &&
                  cam.trafficLightCode!.isNotEmpty)
                _DetailRow(
                  label: 'Semáforo N°',
                  value: cam.trafficLightCode!,
                ),
              if (cam.notes != null && cam.notes!.isNotEmpty)
                _DetailRow(label: 'Notas', value: cam.notes!),
              _DetailRow(
                label: 'Coordenadas',
                value:
                    '${cam.lat.toStringAsFixed(6)}, ${cam.lng.toStringAsFixed(6)}',
              ),
              _DetailRow(
                label: 'Confirmaciones',
                value: '$_confirmations',
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _openExternalUrl(gmapsUrl),
                    icon: const Icon(Icons.map_outlined, size: 18),
                    label: const Text('Google Maps'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _openExternalUrl(wazeUrl),
                    icon: const Icon(Icons.navigation_outlined, size: 18),
                    label: const Text('Waze'),
                  ),
                  FilledButton.icon(
                    onPressed: _confirming ? null : _confirmActive,
                    icon: const Icon(Icons.check_circle_outline, size: 18),
                    label: Text(_confirming ? 'Enviando...' : 'Confirmar'),
                  ),
                  TextButton.icon(
                    onPressed: _showReportDialog,
                    icon: const Icon(Icons.flag_outlined, size: 18),
                    label: const Text('Reportar'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 125,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                color: Colors.white60,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
