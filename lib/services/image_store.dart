import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

/// Minimal blob-storage interface so repositories can be tested without
/// Firebase Storage.
abstract class ImageStore {
  /// Uploads [bytes] to [path] and returns a downloadable https URL.
  Future<String> upload(String path, Uint8List bytes, String contentType);

  /// Deletes the file behind [url]. Missing files and URLs that are not
  /// ours are ignored; this never throws.
  Future<void> deleteByUrl(String url);

  /// Recursively deletes everything under [folder] (for example
  /// `user_products/{uid}`). A folder with nothing in it is not an error, but
  /// any real failure is rethrown: account deletion must not report success
  /// while a user's photos are still stored.
  Future<void> deleteFolder(String folder);
}

/// [ImageStore] backed by Firebase Storage.
class FirebaseImageStore implements ImageStore {
  FirebaseImageStore({FirebaseStorage? storage})
    : _storage = storage ?? FirebaseStorage.instance;

  final FirebaseStorage _storage;

  @override
  Future<String> upload(
    String path,
    Uint8List bytes,
    String contentType,
  ) async {
    final ref = _storage.ref(path);
    await ref.putData(
      bytes,
      SettableMetadata(
        contentType: contentType,
        cacheControl: 'public, max-age=31536000, immutable',
      ),
    );
    return ref.getDownloadURL();
  }

  @override
  Future<void> deleteByUrl(String url) async {
    if (!url.contains('firebasestorage.googleapis.com')) return;
    try {
      await _storage.refFromURL(url).delete();
    } catch (e) {
      debugPrint('ImageStore.deleteByUrl: $e');
    }
  }

  @override
  Future<void> deleteFolder(String folder) =>
      _deleteRecursive(_storage.ref(folder));

  Future<void> _deleteRecursive(Reference ref) async {
    final listing = await ref.listAll();
    for (final item in listing.items) {
      await item.delete();
    }
    for (final prefix in listing.prefixes) {
      await _deleteRecursive(prefix);
    }
  }
}
