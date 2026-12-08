import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:ShEC_CSE/backend/services/notification_service.dart';

class UpdateService extends ChangeNotifier {
  static final UpdateService instance = UpdateService._internal();
  UpdateService._internal();

  static SupabaseClient get _client => Supabase.instance.client;
  static const MethodChannel _updaterChannel = MethodChannel('com.example.shec_cse/app_updater');

  // Compile-time fallback build information (overridden on Android by PackageInfo at runtime)
  static const int currentBuildNumber = 12;
  static const String currentVersion = '0.9.6';

  String _installedVersion = currentVersion;
  int _installedBuildNumber = currentBuildNumber;
  bool _packageInfoLoaded = false;

  String get installedVersion => _installedVersion;
  int get installedBuildNumber => _installedBuildNumber;

  // Update check state
  bool _isLoading = false;
  bool _hasUpdate = false;
  bool _isMajor = false;
  String _latestVersion = '';
  int _latestBuildNumber = 0;
  String _downloadUrl = '';
  String _releaseNotes = '';

  bool get isLoading => _isLoading;
  bool get hasUpdate => _hasUpdate;
  bool get isMajor => _isMajor;
  String get latestVersion => _latestVersion;
  int get latestBuildNumber => _latestBuildNumber;
  String get downloadUrl => _downloadUrl;
  String get releaseNotes => _releaseNotes;

  // In-app APK download state
  bool _isDownloading = false;
  double? _downloadProgress;
  int _downloadedBytes = 0;
  int _totalBytes = 0;
  String? _downloadedApkPath;
  String? _downloadError;
  bool _downloadCancelled = false;
  HttpClient? _activeHttpClient;

  bool get isDownloading => _isDownloading;
  double? get downloadProgress => _downloadProgress;
  int get downloadedBytes => _downloadedBytes;
  int get totalBytes => _totalBytes;
  String? get downloadedApkPath => _downloadedApkPath;
  String? get downloadError => _downloadError;

  static String normalizeVersion(String v) =>
      v.trim().replaceFirst(RegExp(r'^v', caseSensitive: false), '').split('+').first.trim();

  /// Loads actual installed APK versionName & versionCode from Android OS.
  Future<void> initPackageInfo() async {
    if (_packageInfoLoaded) return;
    _packageInfoLoaded = true;
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      final info = await _updaterChannel.invokeMapMethod<String, dynamic>('getAppVersion');
      if (info != null) {
        final rawVer = info['versionName']?.toString() ?? '';
        final cleanVer = normalizeVersion(rawVer);
        final buildNum = info['buildNumber'] is int
            ? info['buildNumber'] as int
            : int.tryParse('${info['buildNumber']}');
        if (cleanVer.isNotEmpty) {
          _installedVersion = cleanVer;
        }
        if (buildNum != null && buildNum > 0) {
          _installedBuildNumber = buildNum;
        }
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Could not read native package info, using static fallback: $e');
    }
  }

  /// Compares two semver strings (e.g. "1.2.3" vs "0.9.1").
  /// Returns true if [remote] is strictly newer than [local].
  @visibleForTesting
  static bool isNewerVersion(String local, String remote) {
    final cmp = _compareSemver(local, remote);
    return cmp != null && cmp > 0;
  }

  /// Returns `> 0` if [remote] > [local], `0` if equal, `< 0` if [remote] < [local], or `null` if malformed.
  static int? _compareSemver(String local, String remote) {
    try {
      final localNorm = normalizeVersion(local);
      final remoteNorm = normalizeVersion(remote);
      if (localNorm.isEmpty || remoteNorm.isEmpty) return null;

      final localParts = localNorm.split('.').map(int.parse).toList();
      final remoteParts = remoteNorm.split('.').map(int.parse).toList();

      while (localParts.length < 3) {
        localParts.add(0);
      }
      while (remoteParts.length < 3) {
        remoteParts.add(0);
      }

      for (int i = 0; i < 3; i++) {
        if (remoteParts[i] > localParts[i]) return 1;
        if (remoteParts[i] < localParts[i]) return -1;
      }
      return 0;
    } catch (_) {
      return null;
    }
  }

  /// Determines whether [remoteVersion] + [remoteBuildNumber] is an update over [localVersion] + [localBuildNumber].
  @visibleForTesting
  static bool evaluateUpdate({
    required String localVersion,
    required int localBuildNumber,
    required String remoteVersion,
    required int remoteBuildNumber,
  }) {
    final cmp = _compareSemver(localVersion, remoteVersion);
    if (cmp != null) {
      if (cmp > 0) return true;
      if (cmp < 0) return false;
      return remoteBuildNumber > localBuildNumber;
    }
    return remoteBuildNumber > localBuildNumber;
  }

  // Check for updates from Supabase
  Future<void> checkForUpdates() async {
    _isLoading = true;
    notifyListeners();

    try {
      await initPackageInfo();

      final response = await _client
          .from('app_updates')
          .select()
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();

      if (response != null) {
        final int dbBuildNumber = response['build_number'] ?? 0;
        final String dbVersion = normalizeVersion((response['version'] ?? '').toString());
        final String dbUrl = response['download_url'] ?? '';
        final String dbNotes = response['release_notes'] ?? '';
        final bool dbIsMajor = response['is_major'] ?? false;

        final bool shouldUpdate = evaluateUpdate(
          localVersion: _installedVersion,
          localBuildNumber: _installedBuildNumber,
          remoteVersion: dbVersion,
          remoteBuildNumber: dbBuildNumber,
        );

        _latestVersion = dbVersion;
        _latestBuildNumber = dbBuildNumber;
        _downloadUrl = dbUrl;
        _releaseNotes = dbNotes;

        if (shouldUpdate) {
          _hasUpdate = true;
          _isMajor = dbIsMajor;
          debugPrint(
            'Update available: $_installedVersion (build $_installedBuildNumber) '
            '-> $dbVersion (build $dbBuildNumber)',
          );
        } else {
          _hasUpdate = false;
          _isMajor = false;
          debugPrint(
            'App is up to date: $_installedVersion (build $_installedBuildNumber)',
          );
        }
      } else {
        _hasUpdate = false;
        _isMajor = false;
      }
    } catch (e) {
      debugPrint('Error checking for updates: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Upload a new app update (for Superusers)
  Future<void> uploadNewVersion({
    required String version,
    required int buildNumber,
    required String downloadUrl,
    required String releaseNotes,
    bool isMajor = false,
  }) async {
    try {
      await _client.from('app_updates').insert({
        'version': normalizeVersion(version),
        'build_number': buildNumber,
        'download_url': downloadUrl.trim(),
        'release_notes': releaseNotes.trim(),
        'is_major': isMajor,
      });
      await checkForUpdates();
      await fetchUpdateHistory();
    } catch (e) {
      debugPrint('Error uploading version: $e');
      rethrow;
    }
  }

  /// Update release notes or major flag on an existing update record (for Superusers).
  Future<void> updateReleaseMetadata({
    required String id,
    required String releaseNotes,
    required bool isMajor,
  }) async {
    await _client.from('app_updates').update({
      'release_notes': releaseNotes.trim(),
      'is_major': isMajor,
    }).eq('id', id);
    await checkForUpdates();
    await fetchUpdateHistory();
  }

  /// Downloads the APK inside the app with live byte progress and triggers Android installation.
  /// Falls back to external browser on non-Android platforms.
  Future<void> downloadAndInstallUpdate({String? customUrl}) async {
    final targetUrl = (customUrl ?? _downloadUrl).trim();
    if (targetUrl.isEmpty) {
      throw Exception('Download URL is empty.');
    }

    if (kIsWeb || !Platform.isAndroid) {
      await triggerUpdate(customUrl: targetUrl);
      return;
    }

    if (_isDownloading) return;

    _isDownloading = true;
    _downloadCancelled = false;
    _downloadProgress = 0.0;
    _downloadedBytes = 0;
    _totalBytes = 0;
    _downloadError = null;
    _downloadedApkPath = null;
    notifyListeners();

    File? outFile;
    IOSink? sink;
    final client = HttpClient()..autoUncompress = false;
    _activeHttpClient = client;

    try {
      final tempDir = await getTemporaryDirectory();
      final updateDir = Directory('${tempDir.path}/updates');
      if (!await updateDir.exists()) {
        await updateDir.create(recursive: true);
      }

      // Remove stale APK files before saving new one
      outFile = File('${updateDir.path}/ShEC-CPC-update.apk');
      if (await outFile.exists()) {
        await outFile.delete();
      }

      final request = await client.getUrl(Uri.parse(targetUrl));
      request.followRedirects = true;
      request.maxRedirects = 8;
      request.headers.set(HttpHeaders.userAgentHeader, 'ShEC-CPC-Updater');

      final response = await request.close();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Server returned HTTP ${response.statusCode}.');
      }

      _totalBytes = response.contentLength > 0 ? response.contentLength : 0;
      _downloadProgress = _totalBytes > 0 ? 0.0 : null;
      notifyListeners();

      sink = outFile.openWrite();
      int lastNotifiedMs = DateTime.now().millisecondsSinceEpoch;

      await for (final chunk in response) {
        if (_downloadCancelled) {
          throw Exception('Download cancelled.');
        }
        sink.add(chunk);
        _downloadedBytes += chunk.length;

        final nowMs = DateTime.now().millisecondsSinceEpoch;
        if (nowMs - lastNotifiedMs >= 90 ||
            (_totalBytes > 0 && _downloadedBytes >= _totalBytes)) {
          lastNotifiedMs = nowMs;
          if (_totalBytes > 0) {
            _downloadProgress = (_downloadedBytes / _totalBytes).clamp(0.0, 1.0);
          }
          notifyListeners();
        }
      }

      await sink.flush();
      await sink.close();
      sink = null;

      // Validate APK file (APK is a ZIP archive starting with 'PK' = 0x50 0x4B)
      final fileLen = await outFile.length();
      if (fileLen < 1024) {
        throw Exception('Downloaded file is incomplete ($fileLen bytes).');
      }
      final headerBytes = await outFile.openRead(0, 2).first;
      if (headerBytes.length < 2 || headerBytes[0] != 0x50 || headerBytes[1] != 0x4B) {
        throw Exception('Invalid APK file downloaded. Try opening in browser.');
      }

      _downloadProgress = 1.0;
      _downloadedApkPath = outFile.path;
      _isDownloading = false;
      notifyListeners();

      await installDownloadedApk();
    } catch (e) {
      await sink?.close();
      if (outFile != null && await outFile.exists()) {
        try {
          await outFile.delete();
        } catch (_) {}
      }
      _isDownloading = false;
      _downloadProgress = null;
      if (!_downloadCancelled) {
        _downloadError = e.toString().replaceFirst('Exception: ', '');
      }
      notifyListeners();
      if (!_downloadCancelled) rethrow;
    } finally {
      client.close();
      _activeHttpClient = null;
    }
  }

  /// Launches Android's system package installer for the already-downloaded APK.
  Future<void> installDownloadedApk() async {
    final path = _downloadedApkPath;
    if (path == null || path.isEmpty) {
      throw Exception('No downloaded APK found.');
    }
    await _updaterChannel.invokeMethod('installApk', {'filePath': path});
  }

  void cancelDownload() {
    if (!_isDownloading) return;
    _downloadCancelled = true;
    _activeHttpClient?.close(force: true);
    _activeHttpClient = null;
    _isDownloading = false;
    _downloadProgress = null;
    _downloadError = null;
    notifyListeners();
  }

  // Fallback external browser launch using url_launcher
  Future<void> triggerUpdate({String? customUrl}) async {
    final url = (customUrl ?? _downloadUrl).trim();
    if (url.isEmpty) return;
    final Uri uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      throw Exception('Could not launch update URL: $url');
    }
  }

  // Update History State
  List<Map<String, dynamic>> _updateHistory = [];
  List<Map<String, dynamic>> get updateHistory => _updateHistory;
  bool _isHistoryLoading = false;
  bool get isHistoryLoading => _isHistoryLoading;

  Future<void> fetchUpdateHistory() async {
    _isHistoryLoading = true;
    notifyListeners();
    try {
      final data = await _client
          .from('app_updates')
          .select()
          .order('created_at', ascending: false);
      _updateHistory = List<Map<String, dynamic>>.from(data as List);
    } catch (e) {
      debugPrint('Error fetching update history: $e');
    } finally {
      _isHistoryLoading = false;
      notifyListeners();
    }
  }

  // Real-time Postgres subscriptions for app updates
  RealtimeChannel? _updateChannel;

  void subscribeToUpdates() {
    if (_updateChannel != null) {
      debugPrint('Already subscribed to updates channel, skipping duplicate subscription.');
      return;
    }

    _updateChannel = _client
        .channel('public:app_updates')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'app_updates',
          callback: (payload) async {
            debugPrint('Real-time app update received in background database listener: ${payload.newRecord}');
            await checkForUpdates();

            if (_hasUpdate) {
              NotificationService.showNotification(
                id: 99,
                title: _isMajor ? '🚨 Critical App Update!' : '🚀 New App Update Available',
                body: 'Version $_latestVersion (Build $_latestBuildNumber) is now available. Tap to update in-app.',
                category: 'app_updates',
                payload: jsonEncode({'table': 'app_updates', 'download_url': _downloadUrl}),
              );
            }
          },
        );

    _updateChannel!.subscribe();
  }

  Future<void> unsubscribeFromUpdates() async {
    if (_updateChannel != null) {
      debugPrint('Unsubscribing from updates channel...');
      try {
        await _client.removeChannel(_updateChannel!);
      } catch (e) {
        debugPrint('Error removing updates channel: $e');
      }
      _updateChannel = null;
    }
  }
}
