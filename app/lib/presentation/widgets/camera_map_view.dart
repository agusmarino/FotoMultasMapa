import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_marker_cluster/flutter_map_marker_cluster.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../core/constants/argentina_provinces.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/location_service.dart';
import '../../domain/models/camera.dart';
import '../../state/camera_providers.dart';
import 'camera_detail_sheet.dart';

enum BaseMapLayer { streets, satellite }

class CameraMapView extends ConsumerStatefulWidget {
  const CameraMapView({
    super.key,
    this.bottomAttributionPadding = 0,
  });

  final double bottomAttributionPadding;

  @override
  ConsumerState<CameraMapView> createState() => _CameraMapViewState();
}

class _CameraMapViewState extends ConsumerState<CameraMapView> {
  final MapController _mapController = MapController();
  BaseMapLayer _baseLayer = BaseMapLayer.streets;
  LatLng? _userLocation;
  bool _locating = false;
  bool _hasFittedInitial = false;

  void _publishMapCenter(LatLng center) {
    ref.read(currentMapCenterProvider.notifier).state = center;
  }

  void _fitAllCameras(List<Camera> cameras) {
    if (cameras.isEmpty) {
      _mapController.move(ArgentinaProvinces.argentinaCenter, 4.5);
      _publishMapCenter(ArgentinaProvinces.argentinaCenter);
      return;
    }
    if (cameras.length == 1) {
      _mapController.move(cameras.first.latLng, 15.0);
      _publishMapCenter(cameras.first.latLng);
      return;
    }
    final bounds = LatLngBounds.fromPoints(
      cameras.map((c) => c.latLng).toList(growable: false),
    );
    _mapController.fitCamera(
      CameraFit.bounds(
        bounds: bounds,
        padding: const EdgeInsets.all(48),
        maxZoom: 16,
      ),
    );
    _publishMapCenter(_mapController.camera.center);
  }

  Future<void> _goToUserLocation() async {
    setState(() => _locating = true);
    try {
      final result = await LocationService.getCurrentPoint();
      if (!mounted) return;
      final target = result.point;
      if (target == null) {
        _showMessage(result.errorMessage ?? 'No se pudo obtener la ubicación.');
        return;
      }
      setState(() => _userLocation = target);
      _mapController.move(target, 14.5);
      _publishMapCenter(target);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _showMessage(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _openCameraSheet(Camera cam) {
    ref.read(selectedCameraProvider.notifier).state = cam;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bgSurface,
      builder: (_) => CameraDetailSheet(camera: cam),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cameras = ref.watch(filteredCamerasProvider);
    final selected = ref.watch(selectedCameraProvider);

    ref.listen<MapMoveRequest?>(mapMoveRequestProvider, (_, req) {
      if (req != null) {
        _mapController.move(req.target, req.zoom);
      }
    });

    if (!_hasFittedInitial && cameras.isNotEmpty) {
      _hasFittedInitial = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _fitAllCameras(cameras);
      });
    }

    final tileUrl = _baseLayer == BaseMapLayer.streets
        ? 'https://tile.openstreetmap.org/{z}/{x}/{y}.png'
        : 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';

    final markers = cameras
        .map(
          (cam) => Marker(
            key: ValueKey(cam.id),
            point: cam.latLng,
            width: 38,
            height: 38,
            child: GestureDetector(
              onTap: () => _openCameraSheet(cam),
              child: _CameraPin(
                camera: cam,
                isSelected: selected?.id == cam.id,
              ),
            ),
          ),
        )
        .toList(growable: false);

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: ArgentinaProvinces.laPlataCenter,
            initialZoom: 12.5,
            minZoom: 3.5,
            maxZoom: 18.5,
            onMapEvent: (event) {
              if (event is MapEventMoveEnd ||
                  event is MapEventFlingAnimationEnd ||
                  event is MapEventDoubleTapZoomEnd ||
                  event is MapEventScrollWheelZoom) {
                _publishMapCenter(event.camera.center);
              }
            },
          ),
          children: [
            TileLayer(
              urlTemplate: tileUrl,
              userAgentPackageName: 'ar.mapacamaras.app',
            ),
            MarkerClusterLayerWidget(
              options: MarkerClusterLayerOptions(
                maxClusterRadius: 48,
                size: const Size(42, 42),
                alignment: Alignment.center,
                padding: const EdgeInsets.all(40),
                markers: markers,
                builder: (context, clusterMarkers) {
                  return Container(
                    decoration: BoxDecoration(
                      color: AppColors.accentBlue,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black45,
                          blurRadius: 6,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      clusterMarkers.length.toString(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  );
                },
              ),
            ),
            if (_userLocation != null)
              MarkerLayer(
                markers: [
                  Marker(
                    point: _userLocation!,
                    width: 24,
                    height: 24,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.accentBlue,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: const [
                          BoxShadow(color: Colors.black45, blurRadius: 6),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            Padding(
              padding: EdgeInsets.only(bottom: widget.bottomAttributionPadding),
              child: RichAttributionWidget(
                attributions: [
                  TextSourceAttribution(
                    _baseLayer == BaseMapLayer.streets
                        ? 'OpenStreetMap contributors'
                        : 'Esri World Imagery',
                  ),
                ],
              ),
            ),
          ],
        ),
        Positioned(
          top: 12,
          right: 12,
          child: Column(
            children: [
              _MapToolButton(
                tooltip: _baseLayer == BaseMapLayer.streets
                    ? 'Cambiar a Satélite'
                    : 'Cambiar a Calles',
                icon: _baseLayer == BaseMapLayer.streets
                    ? Icons.satellite_alt_rounded
                    : Icons.map_rounded,
                onTap: () {
                  setState(() {
                    _baseLayer = _baseLayer == BaseMapLayer.streets
                        ? BaseMapLayer.satellite
                        : BaseMapLayer.streets;
                  });
                },
              ),
              const SizedBox(height: 8),
              _MapToolButton(
                tooltip: 'Mi ubicación',
                icon: _locating
                    ? Icons.hourglass_top_rounded
                    : Icons.my_location_rounded,
                onTap: _locating ? () {} : _goToUserLocation,
              ),
              const SizedBox(height: 8),
              _MapToolButton(
                tooltip: 'Encuadrar cámaras visibles',
                icon: Icons.fit_screen_rounded,
                onTap: () => _fitAllCameras(cameras),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CameraPin extends StatelessWidget {
  const _CameraPin({
    required this.camera,
    required this.isSelected,
  });

  final Camera camera;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final badgeText = camera.maxSpeedKmh != null
        ? '${camera.maxSpeedKmh}'
        : null;

    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        Container(
          width: isSelected ? 34 : 30,
          height: isSelected ? 34 : 30,
          decoration: BoxDecoration(
            color: camera.type.color,
            shape: BoxShape.circle,
            border: Border.all(
              color: isSelected ? Colors.yellowAccent : Colors.white,
              width: isSelected ? 3 : 2,
            ),
            boxShadow: const [
              BoxShadow(
                color: Colors.black54,
                blurRadius: 5,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Icon(camera.type.icon, color: Colors.white, size: 16),
        ),
        if (badgeText != null)
          Positioned(
            bottom: -4,
            right: -4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: AppColors.semaforoRed, width: 1.2),
              ),
              child: Text(
                badgeText,
                style: const TextStyle(
                  color: Colors.black,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _MapToolButton extends StatelessWidget {
  const _MapToolButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.bgSurface.withValues(alpha: 0.92),
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: AppColors.border),
      ),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onTap,
        icon: Icon(icon, size: 20, color: Colors.white),
      ),
    );
  }
}
