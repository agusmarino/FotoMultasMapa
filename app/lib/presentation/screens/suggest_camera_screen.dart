import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants/argentina_provinces.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/geo_utils.dart';
import '../../domain/models/camera.dart';
import '../../state/camera_providers.dart';

class SuggestCameraScreen extends ConsumerStatefulWidget {
  const SuggestCameraScreen({super.key, this.initialCamera});

  /// Si se pasa una cámara existente, permite editarla (uso en moderación).
  final Camera? initialCamera;

  @override
  ConsumerState<SuggestCameraScreen> createState() =>
      _SuggestCameraScreenState();
}

class _SuggestCameraScreenState extends ConsumerState<SuggestCameraScreen> {
  final _formKey = GlobalKey<FormState>();
  final MapController _mapController = MapController();

  late LatLng _selectedPoint;
  late String _province;
  late CameraType _type;
  late CameraDirection _direction;

  late final TextEditingController _departmentCtrl;
  late final TextEditingController _localityCtrl;
  late final TextEditingController _neighborhoodCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _routeCtrl;
  late final TextEditingController _kmCtrl;
  late final TextEditingController _speedCtrl;
  late final TextEditingController _directionDetailCtrl;
  late final TextEditingController _sourceCtrl;
  late final TextEditingController _notesCtrl;

  bool _saving = false;
  bool _locating = false;

  bool get _isEditing => widget.initialCamera != null;

  @override
  void initState() {
    super.initState();
    final cam = widget.initialCamera;
    _selectedPoint = cam?.latLng ?? ArgentinaProvinces.laPlataCenter;
    _province = cam?.province ?? 'Buenos Aires';
    _type = cam?.type ?? CameraType.radarVelocidad;
    _direction = cam?.direction ?? CameraDirection.ambos;

    _departmentCtrl = TextEditingController(text: cam?.department ?? '');
    _localityCtrl = TextEditingController(text: cam?.locality ?? '');
    _neighborhoodCtrl = TextEditingController(text: cam?.neighborhood ?? '');
    _addressCtrl = TextEditingController(text: cam?.address ?? '');
    _routeCtrl = TextEditingController(text: cam?.route ?? '');
    _kmCtrl = TextEditingController(
      text: cam?.kilometer != null ? cam!.kilometer.toString() : '',
    );
    _speedCtrl = TextEditingController(
      text: cam?.maxSpeedKmh != null ? cam!.maxSpeedKmh.toString() : '',
    );
    _directionDetailCtrl =
        TextEditingController(text: cam?.directionDetail ?? '');
    _sourceCtrl = TextEditingController(text: cam?.source ?? 'Comunidad');
    _notesCtrl = TextEditingController(text: cam?.notes ?? '');
  }

  @override
  void dispose() {
    _departmentCtrl.dispose();
    _localityCtrl.dispose();
    _neighborhoodCtrl.dispose();
    _addressCtrl.dispose();
    _routeCtrl.dispose();
    _kmCtrl.dispose();
    _speedCtrl.dispose();
    _directionDetailCtrl.dispose();
    _sourceCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _useCurrentGps() async {
    setState(() => _locating = true);
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        _showSnack('Activá el GPS para usar tu ubicación actual.');
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        _showSnack('Permiso de ubicación denegado.');
        return;
      }

      final pos = await Geolocator.getCurrentPosition();
      final point = LatLng(pos.latitude, pos.longitude);
      if (!mounted) return;
      setState(() => _selectedPoint = point);
      _mapController.move(point, 16.5);
    } catch (e) {
      _showSnack('No se pudo obtener GPS: $e');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (!GeoUtils.isInsideArgentina(_selectedPoint)) {
      _showSnack(
        'Las coordenadas seleccionadas están fuera de la República Argentina.',
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final existing = widget.initialCamera;
      final now = DateTime.now().toUtc();
      final speed = int.tryParse(_speedCtrl.text.trim());
      final km = double.tryParse(_kmCtrl.text.trim().replaceAll(',', '.'));

      final camera = Camera(
        id: existing?.id ?? const Uuid().v4(),
        legacyId: existing?.legacyId,
        legacyDupId: existing?.legacyDupId,
        type: _type,
        status: existing?.status ?? CameraStatus.activa,
        moderationStatus:
            existing?.moderationStatus ?? ModerationStatus.pending,
        lat: double.parse(_selectedPoint.latitude.toStringAsFixed(6)),
        lng: double.parse(_selectedPoint.longitude.toStringAsFixed(6)),
        province: _province,
        department: _departmentCtrl.text.trim().isEmpty
            ? null
            : _departmentCtrl.text.trim(),
        locality: _localityCtrl.text.trim(),
        neighborhood: _neighborhoodCtrl.text.trim().isEmpty
            ? null
            : _neighborhoodCtrl.text.trim(),
        address: _addressCtrl.text.trim(),
        route: _routeCtrl.text.trim().isEmpty ? null : _routeCtrl.text.trim(),
        kilometer: km,
        maxSpeedKmh: speed,
        direction: _direction,
        directionDetail: _directionDetailCtrl.text.trim().isEmpty
            ? null
            : _directionDetailCtrl.text.trim(),
        headingDeg: existing?.headingDeg,
        source: _sourceCtrl.text.trim().isEmpty
            ? 'Comunidad'
            : _sourceCtrl.text.trim(),
        equipmentSeries: existing?.equipmentSeries ?? const [],
        trafficLightCode: existing?.trafficLightCode,
        notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
        confirmationsCount: existing?.confirmationsCount ?? 0,
        submittedBy: existing?.submittedBy,
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
      );

      final ctrl = ref.read(camerasControllerProvider.notifier);
      if (_isEditing) {
        await ctrl.updateAndApprove(camera);
        if (!mounted) return;
        Navigator.of(context).pop(true);
        _showSnack('Cámara actualizada y aprobada.');
      } else {
        final saved = await ctrl.submitSuggestion(camera);
        if (!mounted) return;
        Navigator.of(context).pop(true);
        final msg = saved.moderationStatus == ModerationStatus.approved
            ? 'Cámara agregada y publicada.'
            : saved.isSynced
                ? 'Sugerencia enviada a moderación.'
                : 'Guardada offline: se subirá cuando vuelva la conexión.';
        _showSnack(msg);
      }
    } catch (e) {
      _showSnack('Error al guardar: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final approved = ref.watch(camerasControllerProvider).approvedCameras;
    final others = _isEditing
        ? approved.where((c) => c.id != widget.initialCamera!.id)
        : approved;
    final nearest = GeoUtils.findNearest(
      _selectedPoint,
      others,
      maxDistanceMeters: 35,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Editar y aprobar cámara' : 'Sugerir cámara'),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 900;
          final mapPane = _buildMapPicker(nearest);
          final formPane = _buildForm(nearest);

          if (isWide) {
            return Row(
              children: [
                Expanded(flex: 5, child: mapPane),
                const VerticalDivider(width: 1, color: AppColors.border),
                Expanded(flex: 4, child: formPane),
              ],
            );
          }

          return SingleChildScrollView(
            child: Column(
              children: [
                SizedBox(height: 280, child: mapPane),
                formPane,
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildMapPicker(NearbyMatch? nearest) {
    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: _selectedPoint,
            initialZoom: 15.0,
            onTap: (_, latLng) {
              setState(() => _selectedPoint = latLng);
            },
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'ar.mapacamaras.app',
            ),
            MarkerLayer(
              markers: [
                Marker(
                  point: _selectedPoint,
                  width: 44,
                  height: 44,
                  child: const Icon(
                    Icons.location_pin,
                    color: AppColors.semaforoRed,
                    size: 42,
                  ),
                ),
              ],
            ),
          ],
        ),
        Positioned(
          top: 12,
          left: 12,
          right: 68,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.bgSurface.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(
              'Tocá el mapa para ubicar la cámara · '
              '${_selectedPoint.latitude.toStringAsFixed(5)}, '
              '${_selectedPoint.longitude.toStringAsFixed(5)}',
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ),
        Positioned(
          top: 12,
          right: 12,
          child: FloatingActionButton.small(
            heroTag: 'gps_picker',
            tooltip: 'Usar mi GPS actual',
            onPressed: _locating ? null : _useCurrentGps,
            child: Icon(
              _locating ? Icons.hourglass_top : Icons.my_location_rounded,
            ),
          ),
        ),
        if (nearest != null)
          Positioned(
            bottom: 12,
            left: 12,
            right: 12,
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.radarAmber.withValues(alpha: 0.95),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber_rounded, color: Colors.black),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Ya hay una cámara a ${nearest.distanceMeters.toStringAsFixed(0)} m: '
                      '${nearest.camera.address} (${nearest.camera.locality}).',
                      style: const TextStyle(
                        color: Colors.black,
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildForm(NearbyMatch? nearest) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _province,
              decoration: const InputDecoration(labelText: 'Provincia *'),
              items: ArgentinaProvinces.names
                  .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                  .toList(),
              onChanged: (value) {
                if (value == null) return;
                setState(() => _province = value);
                final vp = ArgentinaProvinces.findByName(value);
                if (vp != null && !_isEditing) {
                  _mapController.move(vp.center, vp.zoom);
                }
              },
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _departmentCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Partido / Depto.',
                      hintText: 'Ej. La Plata',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _localityCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Localidad *',
                      hintText: 'Ej. City Bell',
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Ingresá la localidad'
                        : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _addressCtrl,
              decoration: const InputDecoration(
                labelText: 'Dirección / Intersección *',
                hintText: 'Ej. Av. 7 y 32 o RN 9 km 142',
              ),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Ingresá la dirección o referencia'
                  : null,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _neighborhoodCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Barrio / Zona',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _routeCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Ruta (opcional)',
                      hintText: 'Ej. RN2 / RP14',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<CameraType>(
                    initialValue: _type,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Tipo *'),
                    items: CameraType.values
                        .map(
                          (t) => DropdownMenuItem(
                            value: t,
                            child: Text(
                              t.label,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _type = v);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _speedCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Máx (km/h)',
                      hintText: '60',
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return null;
                      final n = int.tryParse(v.trim());
                      if (n == null || n < 10 || n > 160) {
                        return '10-160';
                      }
                      return null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<CameraDirection>(
                    initialValue: _direction,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Sentido *'),
                    items: CameraDirection.values
                        .map(
                          (d) => DropdownMenuItem(
                            value: d,
                            child: Text(
                              d.label,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _direction = v);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: _kmCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Km ruta',
                      hintText: '17.5',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _directionDetailCtrl,
              decoration: const InputDecoration(
                labelText: 'Detalle de sentido (opcional)',
                hintText: 'Ej. Mano a Capital Federal',
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _sourceCtrl,
              decoration: const InputDecoration(
                labelText: 'Fuente',
                hintText: 'Comunidad / ANSV / Cartelización vial',
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _notesCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Notas adicionales (opcional)',
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _saving ? null : _submit,
              icon: const Icon(Icons.save_rounded),
              label: Text(
                _saving
                    ? 'Guardando...'
                    : _isEditing
                        ? 'Guardar cambios y aprobar'
                        : nearest != null
                            ? 'Enviar de todas formas'
                            : 'Guardar sugerencia',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
