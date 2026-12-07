import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/env.dart';
import '../data/local/local_database.dart';
import '../data/local/seed_loader.dart';
import '../data/remote/supabase_camera_datasource.dart';
import '../data/repositories/offline_first_camera_repository.dart';
import '../domain/models/camera.dart';
import '../domain/models/camera_filter.dart';
import '../domain/models/camera_report.dart';
import '../domain/repositories/camera_repository.dart';

class AuthUserState {
  const AuthUserState({
    this.userId,
    this.email,
    this.role = 'anon',
    this.isSupabaseEnabled = false,
  });

  final String? userId;
  final String? email;
  final String role;
  final bool isSupabaseEnabled;

  bool get isAuthenticated => userId != null;
  bool get isModerator => role == 'moderator' || role == 'admin';
}

class CamerasState {
  const CamerasState({
    this.approvedCameras = const [],
    this.pendingCameras = const [],
    this.isLoading = true,
    this.isSyncing = false,
    this.isOnline = false,
    this.pendingOfflineUploads = 0,
    this.errorMessage,
    this.lastSyncAt,
  });

  final List<Camera> approvedCameras;
  final List<Camera> pendingCameras;
  final bool isLoading;
  final bool isSyncing;
  final bool isOnline;
  final int pendingOfflineUploads;
  final String? errorMessage;
  final DateTime? lastSyncAt;

  CamerasState copyWith({
    List<Camera>? approvedCameras,
    List<Camera>? pendingCameras,
    bool? isLoading,
    bool? isSyncing,
    bool? isOnline,
    int? pendingOfflineUploads,
    String? errorMessage,
    bool clearError = false,
    DateTime? lastSyncAt,
  }) {
    return CamerasState(
      approvedCameras: approvedCameras ?? this.approvedCameras,
      pendingCameras: pendingCameras ?? this.pendingCameras,
      isLoading: isLoading ?? this.isLoading,
      isSyncing: isSyncing ?? this.isSyncing,
      isOnline: isOnline ?? this.isOnline,
      pendingOfflineUploads:
          pendingOfflineUploads ?? this.pendingOfflineUploads,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      lastSyncAt: lastSyncAt ?? this.lastSyncAt,
    );
  }
}

class MapMoveRequest {
  const MapMoveRequest({
    required this.target,
    required this.zoom,
    required this.nonce,
  });

  final LatLng target;
  final double zoom;
  final int nonce;
}

final localDatabaseProvider = Provider<LocalDatabase>((ref) {
  return LocalDatabase();
});

final supabaseClientProvider = Provider<SupabaseClient?>((ref) {
  if (!EnvConfig.isSupabaseConfigured) return null;
  try {
    return Supabase.instance.client;
  } catch (_) {
    return null;
  }
});

final remoteDatasourceProvider = Provider<SupabaseCameraDatasource?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return null;
  return SupabaseCameraDatasource(client);
});

final cameraRepositoryProvider = Provider<CameraRepository>((ref) {
  final localDb = ref.watch(localDatabaseProvider);
  final remote = ref.watch(remoteDatasourceProvider);
  return OfflineFirstCameraRepository(
    localDb: localDb,
    seedLoader: SeedLoader(localDb),
    remote: remote,
  );
});

class AuthController extends StateNotifier<AuthUserState> {
  AuthController(this._client, this._remote)
      : super(
          AuthUserState(isSupabaseEnabled: _client != null),
        ) {
    _init();
  }

  final SupabaseClient? _client;
  final SupabaseCameraDatasource? _remote;
  StreamSubscription<AuthState>? _sub;

  void _init() {
    final client = _client;
    if (client == null) return;

    _loadSession(client.auth.currentSession);
    _sub = client.auth.onAuthStateChange.listen((event) {
      _loadSession(event.session);
    });
  }

  Future<void> _loadSession(Session? session) async {
    final user = session?.user;
    if (user == null) {
      state = const AuthUserState(isSupabaseEnabled: true);
      return;
    }

    var role = 'user';
    if (_remote != null) {
      try {
        role = await _remote.fetchUserRole(user.id);
      } catch (_) {}
    }

    state = AuthUserState(
      userId: user.id,
      email: user.email,
      role: role,
      isSupabaseEnabled: true,
    );
  }

  Future<void> signIn(String email, String password) async {
    final client = _client;
    if (client == null) {
      throw StateError('Supabase no está configurado en esta compilación.');
    }
    await client.auth.signInWithPassword(email: email.trim(), password: password);
  }

  Future<void> signUp(String email, String password, {String? displayName}) async {
    final client = _client;
    if (client == null) {
      throw StateError('Supabase no está configurado en esta compilación.');
    }
    await client.auth.signUp(
      email: email.trim(),
      password: password,
      data: displayName != null && displayName.trim().isNotEmpty
          ? {'display_name': displayName.trim()}
          : null,
    );
  }

  Future<void> signOut() async {
    await _client?.auth.signOut();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

final authControllerProvider =
    StateNotifierProvider<AuthController, AuthUserState>((ref) {
  return AuthController(
    ref.watch(supabaseClientProvider),
    ref.watch(remoteDatasourceProvider),
  );
});

class CamerasController extends StateNotifier<CamerasState> {
  CamerasController(this._repo, this._ref) : super(const CamerasState()) {
    _bootstrap();
  }

  final CameraRepository _repo;
  final Ref _ref;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  Future<void> _bootstrap() async {
    await _repo.initialize();
    await _reloadLocal();
    await syncNow();

    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      final hasNet = results.any((r) => r != ConnectivityResult.none);
      if (hasNet) {
        syncNow();
      } else {
        state = state.copyWith(isOnline: false);
      }
    });
  }

  Future<void> _reloadLocal() async {
    final approved = await _repo.getApprovedCameras();
    final pending = await _repo.getPendingCameras();
    final offlineCount = await _repo.getPendingOfflineCount();
    state = state.copyWith(
      approvedCameras: approved,
      pendingCameras: pending,
      pendingOfflineUploads: offlineCount,
      isLoading: false,
    );
  }

  Future<SyncResult> syncNow() async {
    if (state.isSyncing) {
      return SyncResult(
        downloadedCount: 0,
        uploadedCount: 0,
        isOnline: state.isOnline,
      );
    }

    state = state.copyWith(isSyncing: true, clearError: true);
    final result = await _repo.syncWithRemote();
    await _reloadLocal();
    state = state.copyWith(
      isSyncing: false,
      isOnline: result.isOnline,
      errorMessage: result.errorMessage,
      lastSyncAt: result.isOnline ? DateTime.now() : state.lastSyncAt,
    );
    return result;
  }

  Future<Camera> submitSuggestion(Camera camera) async {
    final auth = _ref.read(authControllerProvider);
    final saved = await _repo.submitCameraSuggestion(
      camera.copyWith(submittedBy: auth.userId),
      autoApprove: auth.isModerator,
    );
    await _reloadLocal();
    return saved;
  }

  Future<void> approvePending(Camera camera) async {
    await _repo.approveCamera(camera);
    await _reloadLocal();
  }

  Future<void> updateAndApprove(Camera editedCamera) async {
    final updated = await _repo.updateCamera(editedCamera);
    await _repo.approveCamera(updated);
    await _reloadLocal();
  }

  Future<void> rejectPending(String cameraId, {String? reason}) async {
    await _repo.rejectCamera(cameraId, reason: reason);
    await _reloadLocal();
  }

  Future<int?> confirmCamera(String cameraId) async {
    final count = await _repo.confirmCamera(cameraId);
    await _reloadLocal();
    return count;
  }

  Future<void> reportCamera(CameraReport report) async {
    final auth = _ref.read(authControllerProvider);
    await _repo.reportCamera(
      CameraReport(
        cameraId: report.cameraId,
        reportType: report.reportType,
        comment: report.comment,
        suggestedSpeedKmh: report.suggestedSpeedKmh,
        reportedBy: auth.userId,
      ),
    );
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    super.dispose();
  }
}

final camerasControllerProvider =
    StateNotifierProvider<CamerasController, CamerasState>((ref) {
  return CamerasController(ref.watch(cameraRepositoryProvider), ref);
});

final cameraFilterProvider = StateProvider<CameraFilter>((ref) {
  return const CameraFilter();
});

final filteredCamerasProvider = Provider<List<Camera>>((ref) {
  final state = ref.watch(camerasControllerProvider);
  final filter = ref.watch(cameraFilterProvider);
  return state.approvedCameras.where(filter.matches).toList(growable: false);
});

final availableProvincesProvider = Provider<List<String>>((ref) {
  final cams = ref.watch(camerasControllerProvider).approvedCameras;
  final set = <String>{for (final c in cams) c.province};
  final list = set.toList()..sort();
  return list;
});

final availableLocalitiesProvider = Provider<List<String>>((ref) {
  final cams = ref.watch(camerasControllerProvider).approvedCameras;
  final selectedProvince = ref.watch(cameraFilterProvider).province;
  final set = <String>{
    for (final c in cams)
      if (selectedProvince == null ||
          selectedProvince.isEmpty ||
          c.province == selectedProvince)
        if (c.locality.isNotEmpty) c.locality,
  };
  final list = set.toList()..sort();
  return list;
});

final typeCountsProvider = Provider<Map<CameraType, int>>((ref) {
  final cams = ref.watch(camerasControllerProvider).approvedCameras;
  final filter = ref.watch(cameraFilterProvider);
  final baseFilter = filter.copyWith(clearType: true);
  final counts = <CameraType, int>{
    for (final t in CameraType.values) t: 0,
  };
  for (final cam in cams) {
    if (baseFilter.matches(cam)) {
      counts[cam.type] = (counts[cam.type] ?? 0) + 1;
    }
  }
  return counts;
});

final selectedCameraProvider = StateProvider<Camera?>((ref) => null);

final mapMoveRequestProvider = StateProvider<MapMoveRequest?>((ref) => null);

final currentMapCenterProvider = StateProvider<LatLng?>((ref) => null);
