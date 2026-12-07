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
    final Color accentColor;
    final Color textColor;
    final IconData icon;

    if (state.isSyncing) {
      label = 'Sincronizando...';
      accentColor = AppColors.accentBlue;
      textColor = Colors.white;
      icon = Icons.sync;
    } else if (!auth.isSupabaseEnabled) {
      label = state.pendingOfflineUploads > 0
          ? 'Modo local · ${state.pendingOfflineUploads} pendiente(s)'
          : 'Modo local offline';
      accentColor = AppColors.otherSlate;
      textColor = const Color(0xFFE2E8F0);
      icon = Icons.storage_rounded;
    } else if (!state.isOnline) {
      label = state.pendingOfflineUploads > 0
          ? 'Sin conexión · ${state.pendingOfflineUploads} en cola'
          : 'Sin conexión (caché offline)';
      accentColor = AppColors.radarAmber;
      textColor = const Color(0xFFFDE68A);
      icon = Icons.cloud_off_rounded;
    } else if (state.pendingOfflineUploads > 0) {
      label = '${state.pendingOfflineUploads} envío(s) por subir';
      accentColor = AppColors.radarAmber;
      textColor = const Color(0xFFFDE68A);
      icon = Icons.cloud_upload_rounded;
    } else {
      label = 'Sincronizado';
      accentColor = AppColors.successGreen;
      textColor = const Color(0xFFBBF7D0);
      icon = Icons.cloud_done_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.bgSurface.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accentColor.withValues(alpha: 0.7)),
        boxShadow: const [
          BoxShadow(
            color: Colors.black38,
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: textColor),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
          ),
          if (auth.isSupabaseEnabled && !state.isSyncing) ...[
            const SizedBox(width: 6),
            InkWell(
              onTap: () => ref.read(camerasControllerProvider.notifier).syncNow(),
              child: Icon(Icons.refresh, size: 15, color: textColor),
            ),
          ],
        ],
      ),
    );
  }
}
