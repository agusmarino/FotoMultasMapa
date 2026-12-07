import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/argentina_provinces.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/models/camera.dart';
import '../../state/camera_providers.dart';
import 'camera_detail_sheet.dart';

class CameraListPanel extends ConsumerStatefulWidget {
  const CameraListPanel({
    super.key,
    this.onCameraSelected,
    this.scrollController,
  });

  final VoidCallback? onCameraSelected;
  final ScrollController? scrollController;

  @override
  ConsumerState<CameraListPanel> createState() => _CameraListPanelState();
}

class _CameraListPanelState extends ConsumerState<CameraListPanel> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _selectCamera(Camera cam) {
    ref.read(selectedCameraProvider.notifier).state = cam;
    final prev = ref.read(mapMoveRequestProvider);
    ref.read(mapMoveRequestProvider.notifier).state = MapMoveRequest(
      target: cam.latLng,
      zoom: 16.0,
      nonce: (prev?.nonce ?? 0) + 1,
    );
    widget.onCameraSelected?.call();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.bgSurface,
      builder: (_) => CameraDetailSheet(camera: cam),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(cameraFilterProvider);
    final filtered = ref.watch(filteredCamerasProvider);
    final provincesWithData = ref.watch(availableProvincesProvider);
    final localities = ref.watch(availableLocalitiesProvider);
    final typeCounts = ref.watch(typeCountsProvider);
    final totalForBase = typeCounts.values.fold<int>(0, (a, b) => a + b);

    final provinceDropdownItems = <String>{
      ...provincesWithData,
      ...ArgentinaProvinces.names,
    }.toList()
      ..sort();

    return CustomScrollView(
      controller: widget.scrollController,
      slivers: [
        PinnedHeaderSliver(
          child: Material(
            color: AppColors.bgSurface,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: _searchCtrl,
                        decoration: InputDecoration(
                          hintText:
                              'Buscar calle, barrio, localidad, ruta o serie...',
                          prefixIcon: const Icon(Icons.search, size: 20),
                          suffixIcon: filter.query.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 18),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    ref
                                        .read(cameraFilterProvider.notifier)
                                        .state = filter.copyWith(query: '');
                                  },
                                )
                              : null,
                        ),
                        onChanged: (value) {
                          ref.read(cameraFilterProvider.notifier).state =
                              filter.copyWith(query: value);
                        },
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String?>(
                              initialValue: filter.province,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Provincia',
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                              ),
                              selectedItemBuilder: (context) => [
                                const Text(
                                  'Todas',
                                  overflow: TextOverflow.ellipsis,
                                ),
                                ...provinceDropdownItems.map(
                                  (prov) => Text(
                                    prov,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                              items: [
                                const DropdownMenuItem<String?>(
                                  value: null,
                                  child: Text('Todas'),
                                ),
                                ...provinceDropdownItems.map(
                                  (prov) => DropdownMenuItem<String?>(
                                    value: prov,
                                    child: Text(
                                      provincesWithData.contains(prov)
                                          ? prov
                                          : '$prov (0)',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                              ],
                              onChanged: (value) {
                                ref.read(cameraFilterProvider.notifier).state =
                                    filter.copyWith(
                                  province: value,
                                  clearProvince: value == null,
                                  clearLocality: true,
                                );
                                if (value != null) {
                                  final vp =
                                      ArgentinaProvinces.findByName(value);
                                  if (vp != null) {
                                    final prev =
                                        ref.read(mapMoveRequestProvider);
                                    ref
                                        .read(mapMoveRequestProvider.notifier)
                                        .state = MapMoveRequest(
                                      target: vp.center,
                                      zoom: vp.zoom,
                                      nonce: (prev?.nonce ?? 0) + 1,
                                    );
                                  }
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: DropdownButtonFormField<String?>(
                              initialValue:
                                  localities.contains(filter.locality)
                                      ? filter.locality
                                      : null,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Localidad',
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                              ),
                              items: [
                                const DropdownMenuItem<String?>(
                                  value: null,
                                  child: Text('Todas'),
                                ),
                                ...localities.map(
                                  (loc) => DropdownMenuItem<String?>(
                                    value: loc,
                                    child: Text(
                                      loc,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                              ],
                              onChanged: (value) {
                                ref.read(cameraFilterProvider.notifier).state =
                                    filter.copyWith(
                                  locality: value,
                                  clearLocality: value == null,
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: FilterChip(
                                selected: filter.type == null,
                                label: Text('Todos ($totalForBase)'),
                                onSelected: (_) {
                                  ref
                                      .read(cameraFilterProvider.notifier)
                                      .state = filter.copyWith(clearType: true);
                                },
                              ),
                            ),
                            ...CameraType.values.map((t) {
                              final count = typeCounts[t] ?? 0;
                              if (count == 0 && filter.type != t) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: FilterChip(
                                  selected: filter.type == t,
                                  avatar: CircleAvatar(
                                    backgroundColor: t.color,
                                    radius: 6,
                                  ),
                                  label: Text('${t.label} ($count)'),
                                  onSelected: (_) {
                                    ref
                                        .read(cameraFilterProvider.notifier)
                                        .state = filter.type == t
                                            ? filter.copyWith(clearType: true)
                                            : filter.copyWith(type: t);
                                  },
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppColors.border),
              ],
            ),
          ),
        ),
        if (filtered.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No hay cámaras que coincidan con el filtro actual.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white60),
                ),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
            sliver: SliverList.separated(
              itemCount: filtered.length,
              separatorBuilder: (_, __) => const SizedBox(height: 6),
              itemBuilder: (context, index) {
                final cam = filtered[index];
                return Card(
                  margin: EdgeInsets.zero,
                  child: ListTile(
                    dense: true,
                    onTap: () => _selectCamera(cam),
                    leading: CircleAvatar(
                      backgroundColor: cam.type.color,
                      radius: 17,
                      child: Icon(
                        cam.type.icon,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                    title: Text(
                      cam.address,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      cam.subtitle(includeSpeed: cam.maxSpeedKmh == null),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Colors.white60,
                      ),
                    ),
                    trailing: cam.maxSpeedKmh != null
                        ? Chip(
                            label: Text(
                              '${cam.maxSpeedKmh}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                          )
                        : const Icon(
                            Icons.chevron_right,
                            size: 18,
                            color: Colors.white54,
                          ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
