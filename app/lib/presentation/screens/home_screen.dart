import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../state/camera_providers.dart';
import '../widgets/camera_list_panel.dart';
import '../widgets/camera_map_view.dart';
import '../widgets/sync_status_banner.dart';
import 'auth_screen.dart';
import 'moderation_screen.dart';
import 'suggest_camera_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final camerasState = ref.watch(camerasControllerProvider);
    final filteredCount = ref.watch(filteredCamerasProvider).length;
    final auth = ref.watch(authControllerProvider);
    final canSeeModeration =
        auth.isModerator || !auth.isSupabaseEnabled;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 900;

        if (isDesktop) {
          return Scaffold(
            body: Row(
              children: [
                SizedBox(
                  width: 390,
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      color: AppColors.bgSurface,
                      border: Border(
                        right: BorderSide(color: AppColors.border),
                      ),
                    ),
                    child: Column(
                      children: [
                        _SidebarHeader(
                          totalVisible: filteredCount,
                          pendingCount: camerasState.pendingCameras.length,
                          canSeeModeration: canSeeModeration,
                          onSuggest: () => _openSuggest(context),
                          onModerate: () => _openModeration(context),
                          onAuth: () => _openAuth(context),
                        ),
                        const Expanded(child: CameraListPanel()),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: Stack(
                    children: [
                      const CameraMapView(),
                      const Positioned(
                        top: 12,
                        left: 12,
                        child: SyncStatusBanner(),
                      ),
                      if (camerasState.isLoading)
                        const Center(child: CircularProgressIndicator()),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        // Diseño móvil (Android / iOS)
        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Mapa Cámaras AR',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                Text(
                  '$filteredCount ubicaciones activas',
                  style: const TextStyle(fontSize: 11.5, color: Colors.white70),
                ),
              ],
            ),
            actions: [
              if (canSeeModeration)
                IconButton(
                  tooltip: 'Moderación',
                  onPressed: () => _openModeration(context),
                  icon: Badge.count(
                    count: camerasState.pendingCameras.length,
                    isLabelVisible: camerasState.pendingCameras.isNotEmpty,
                    child: const Icon(Icons.fact_check_outlined),
                  ),
                ),
              IconButton(
                tooltip: 'Cuenta',
                onPressed: () => _openAuth(context),
                icon: Icon(
                  auth.isAuthenticated
                      ? Icons.verified_user_rounded
                      : Icons.person_outline,
                ),
              ),
            ],
          ),
          body: Stack(
            children: [
              const CameraMapView(),
              const Positioned(
                top: 12,
                left: 12,
                child: SyncStatusBanner(),
              ),
              if (camerasState.isLoading)
                const Center(child: CircularProgressIndicator()),
              DraggableScrollableSheet(
                initialChildSize: 0.24,
                minChildSize: 0.12,
                maxChildSize: 0.85,
                builder: (context, scrollController) {
                  return DecoratedBox(
                    decoration: const BoxDecoration(
                      color: AppColors.bgSurface,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(18),
                      ),
                      border: Border(
                        top: BorderSide(color: AppColors.border),
                      ),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 40,
                          height: 4,
                          margin: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white30,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        Expanded(
                          child: CameraListPanel(
                            scrollController: scrollController,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _openSuggest(context),
            icon: const Icon(Icons.add_location_alt_rounded),
            label: const Text('Sugerir'),
          ),
        );
      },
    );
  }

  void _openSuggest(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SuggestCameraScreen()),
    );
  }

  void _openModeration(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ModerationScreen()),
    );
  }

  void _openAuth(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const AuthScreen()),
    );
  }
}

class _SidebarHeader extends StatelessWidget {
  const _SidebarHeader({
    required this.totalVisible,
    required this.pendingCount,
    required this.canSeeModeration,
    required this.onSuggest,
    required this.onModerate,
    required this.onAuth,
  });

  final int totalVisible;
  final int pendingCount;
  final bool canSeeModeration;
  final VoidCallback onSuggest;
  final VoidCallback onModerate;
  final VoidCallback onAuth;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 10, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Mapa de Cámaras — Argentina',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              if (canSeeModeration)
                IconButton(
                  tooltip: 'Cola de moderación',
                  onPressed: onModerate,
                  icon: Badge.count(
                    count: pendingCount,
                    isLabelVisible: pendingCount > 0,
                    child: const Icon(Icons.fact_check_outlined, size: 20),
                  ),
                ),
              IconButton(
                tooltip: 'Cuenta',
                onPressed: onAuth,
                icon: const Icon(Icons.person_outline, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: Text(
                  '$totalVisible ubicaciones visibles',
                  style: const TextStyle(fontSize: 12, color: Colors.white60),
                ),
              ),
              FilledButton.icon(
                onPressed: onSuggest,
                icon: const Icon(Icons.add_location_alt_rounded, size: 16),
                label: const Text('Sugerir'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
