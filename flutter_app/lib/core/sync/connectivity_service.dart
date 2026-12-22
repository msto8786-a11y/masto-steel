import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import '../theme/masto_theme.dart';

enum NetworkSyncState { online, offline, syncing }

/// مراقب الاتصال بالإنترنت باستخدام connectivity_plus.
class ConnectivityService {
  ConnectivityService() {
    _sub = _connectivity.onConnectivityChanged.listen((results) {
      final hasNet = results.any((r) => r != ConnectivityResult.none);
      if (hasNet != _isOnline) {
        _isOnline = hasNet;
        if (!_isSyncing) {
          _controller.add(_isOnline ? NetworkSyncState.online : NetworkSyncState.offline);
        }
      }
    });
    _init();
  }

  final Connectivity _connectivity = Connectivity();
  final StreamController<NetworkSyncState> _controller = StreamController<NetworkSyncState>.broadcast();
  StreamSubscription<List<ConnectivityResult>>? _sub;

  bool _isOnline = true;
  bool _isSyncing = false;

  bool get isOnline => _isOnline;
  Stream<NetworkSyncState> get stateStream => _controller.stream;

  Future<void> _init() async {
    final results = await _connectivity.checkConnectivity();
    _isOnline = results.any((r) => r != ConnectivityResult.none);
    _controller.add(_isOnline ? NetworkSyncState.online : NetworkSyncState.offline);
  }

  void setSyncing(bool syncing) {
    _isSyncing = syncing;
    if (syncing) {
      _controller.add(NetworkSyncState.syncing);
    } else {
      _controller.add(_isOnline ? NetworkSyncState.online : NetworkSyncState.offline);
    }
  }

  Future<void> dispose() async {
    await _sub?.cancel();
    await _controller.close();
  }
}

/// مؤشر بسيط يظهر في الشريط العلوي: متصل / غير متصل / جاري المزامنة.
class SyncStatusBadge extends StatelessWidget {
  const SyncStatusBadge({
    super.key,
    required this.state,
    this.pendingCount = 0,
    this.onTap,
  });

  final NetworkSyncState state;
  final int pendingCount;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (label, color, icon) = switch (state) {
      NetworkSyncState.online => ('متصل', MastoColors.success, Icons.cloud_done_outlined),
      NetworkSyncState.offline => ('غير متصل', MastoColors.returnAmber, Icons.cloud_off_outlined),
      NetworkSyncState.syncing => ('جاري المزامنة', MastoColors.copper, Icons.sync),
    };

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 5),
            Text(
              pendingCount > 0 ? '$label ($pendingCount)' : label,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color),
            ),
          ],
        ),
      ),
    );
  }
}
