import 'dart:typed_data';

import 'package:tag_tweaker/services/image_store.dart';

/// In-memory [ImageStore] that records what happened to it.
class FakeImageStore implements ImageStore {
  final Map<String, Uint8List> files = {};
  final List<String> deletedUrls = [];
  final List<String> deletedFolders = [];

  bool failUploads = false;
  bool failFolderDeletes = false;

  static String urlFor(String path) =>
      'https://firebasestorage.googleapis.com/v0/b/test/o/'
      '${Uri.encodeComponent(path)}?alt=media';

  @override
  Future<String> upload(
    String path,
    Uint8List bytes,
    String contentType,
  ) async {
    if (failUploads) throw StateError('upload failed');
    files[path] = bytes;
    return urlFor(path);
  }

  @override
  Future<void> deleteByUrl(String url) async {
    deletedUrls.add(url);
    files.removeWhere((path, _) => urlFor(path) == url);
  }

  @override
  Future<void> deleteFolder(String folder) async {
    if (failFolderDeletes) throw StateError('storage unavailable');
    deletedFolders.add(folder);
    files.removeWhere((path, _) => path.startsWith('$folder/'));
  }
}

/// A few bytes that stand in for a JPEG.
final Uint8List fakeJpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2]);
