import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../state/camera_providers.dart';

class SyncStatusBanner extends ConsumerWidget {
  const SyncStatusBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(camerasControllerProvider);
    final auth = ref.watch(authControllerProvider);

    final String label;
    final Color color;
    final IconData icon;

    if (state.isSyncing) {
      label = 'Sincronizando...';
      color = AppColors.accentBlue;
      icon = Icons.sync;
    } else if (!auth.isSupabaseEnabled) {
      label = state.pendingOfflineUploads > 0
          ? 'Modo local · ${state.pendingOfflineUploads} pendiente(s)'
          : 'Modo local offline';
      color = AppColors.otherSlate;
      icon = Icons.storage_rounded;
    } else if (!state.isOnline) {
      label = state.pendingOfflineUploads > 0
          ? 'Sin conexión · ${state.pendingOfflineUploads} en cola'
          : 'Sin conexión (caché offline)';
      color = AppColors.radarAmber;
      icon = Icons.cloud_off_rounded;
    } else if (state.pendingOfflineUploads > 0) {
      label = '${state.pendingOfflineUploads} envío(s) por subir';
      color = AppColors.radarAmber;
      icon = Icons.cloud_upload_rounded;
    } else {
      label = 'Sincronizado';
      color = AppColors.successGreen;
      icon = Icons.cloud_done_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
          if (auth.isSupabaseEnabled && !state.isSyncing) ...[
            const SizedBox(width: 6),
            InkWell(
              onTap: () => ref.read(camerasControllerProvider.notifier).syncNow(),
              child: Icon(Icons.refresh, size: 15, color: color),
            ),
          ],
        ],
      ),
    );
  }
}
