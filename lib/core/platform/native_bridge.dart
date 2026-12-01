import 'package:flutter/services.dart';

/// Error codes returned by the Kotlin side (`NativeBridge.kt`).
abstract final class NativeErrorCodes {
  static const permissionLost = 'PERMISSION_LOST';
  static const notFound = 'NOT_FOUND';
  static const notInstalled = 'NOT_INSTALLED';
  static const busy = 'BUSY';
}

/// One entry of a Storage Access Framework directory listing.
class NativeDocument {
  final String id;
  final String name;
  final bool isDirectory;
  final String? mimeType;

  const NativeDocument({
    required this.id,
    required this.name,
    required this.isDirectory,
    this.mimeType,
  });
}

/// How the share intent was launched.
enum NativeShareMode { direct, shareSheet }

/// Thin wrapper over the `task_sender/native` method channel.
///
/// Throws [PlatformException] on failure; data sources map those to
/// typed failures.
class NativeBridge {
  static const _channel = MethodChannel('task_sender/native');

  const NativeBridge();

  /// Opens the system folder picker. Returns `null` if the user cancels.
  Future<({String uri, String name})?> pickTree() async {
    final result = await _channel.invokeMapMethod<String, Object?>('pickTree');
    if (result == null) return null;
    return (
      uri: result['uri']! as String,
      name: (result['name'] as String?) ?? 'Tasks',
    );
  }

  Future<bool> hasTreePermission(String treeUri) async {
    final ok = await _channel.invokeMethod<bool>('hasTreePermission', {
      'treeUri': treeUri,
    });
    return ok ?? false;
  }

  /// Lists a directory in the picked tree. [documentId] `null` = tree root.
  Future<List<NativeDocument>> listChildren(
    String treeUri, {
    String? documentId,
  }) async {
    final raw = await _channel.invokeListMethod<Map<Object?, Object?>>(
      'listChildren',
      {'treeUri': treeUri, 'documentId': documentId},
    );
    return [
      for (final item in raw ?? const <Map<Object?, Object?>>[])
        NativeDocument(
          id: item['id']! as String,
          name: (item['name'] as String?) ?? '',
          isDirectory: item['isDir'] == true,
          mimeType: item['mime'] as String?,
        ),
    ];
  }

  /// Returns the subset of [packages] that are installed.
  Future<List<String>> installedPackages(List<String> packages) async {
    final raw = await _channel.invokeListMethod<String>('installedPackages', {
      'packages': packages,
    });
    return raw ?? const [];
  }

  /// Copies the PDF to the app cache, shares it to [packageName], and
  /// completes when the user comes back to the app.
  Future<NativeShareMode> sharePdf({
    required String treeUri,
    required String documentId,
    required String fileName,
    required String caption,
    required String packageName,
    required String jid,
    required bool forceShareSheet,
  }) async {
    final mode = await _channel.invokeMethod<String>('sharePdf', {
      'treeUri': treeUri,
      'documentId': documentId,
      'fileName': fileName,
      'caption': caption,
      'packageName': packageName,
      'jid': jid,
      'forceShareSheet': forceShareSheet,
    });
    return mode == 'shareSheet'
        ? NativeShareMode.shareSheet
        : NativeShareMode.direct;
  }
}
