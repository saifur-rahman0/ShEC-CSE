import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:ShEC_CSE/main.dart'; // Imports the global navigatorKey
import 'database_helper.dart';
import 'offline_sync_service.dart';

class ConnectivityService {
  /// Reactive online status consumed by UI banners and offline-aware screens.
  static final ValueNotifier<bool> isOnline = ValueNotifier<bool>(true);
  static Timer? _monitorTimer;

  /// Asynchronously checks for active internet connection via DNS lookup.
  static Future<bool> hasInternet({bool triggerSyncOnReconnect = true}) async {
    final wasOnline = isOnline.value;
    if (kIsWeb) {
      isOnline.value = true;
      return true;
    }
    try {
      final result = await InternetAddress.lookup('google.com').timeout(
        const Duration(seconds: 3),
      );
      final connected = result.isNotEmpty && result[0].rawAddress.isNotEmpty;
      isOnline.value = connected;
      if (connected && !wasOnline && triggerSyncOnReconnect) {
        OfflineSyncService.flushQueue();
      }
      return connected;
    } catch (_) {
      isOnline.value = false;
      return false;
    }
  }

  /// Periodically refreshes connectivity and pending sync count while app is active.
  static void startMonitoring() {
    _monitorTimer?.cancel();
    DatabaseHelper.instance.refreshPendingCount();
    hasInternet();
    _monitorTimer = Timer.periodic(const Duration(seconds: 25), (_) {
      hasInternet();
    });
  }

  static void stopMonitoring() {
    _monitorTimer?.cancel();
    _monitorTimer = null;
  }

  /// Checks connectivity immediately and flushes queued offline mutations if online.
  static Future<bool> checkAndSync() async {
    final connected = await hasInternet(triggerSyncOnReconnect: false);
    if (connected) {
      await OfflineSyncService.flushQueue();
    }
    return connected;
  }

  /// Displays an aesthetic, floating glassmorphic-styled toast notification at the bottom
  /// of the screen using the global navigator Context.
  static void showNoInternetToast({String message = 'Internet connection required for this action.'}) {
    final context = navigatorKey.currentContext;
    if (context == null) return;

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.wifi_off, color: Colors.white, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: Colors.redAccent.withValues(alpha: 0.95),
        behavior: SnackBarBehavior.floating,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.15), width: 1),
        ),
        margin: const EdgeInsets.all(20),
        duration: const Duration(seconds: 3),
      ),
    );
  }
}
