import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:tag_tweaker/services/image_store.dart';

/// Erases everything the app stores about one user.
///
/// Firestore has no client-side recursive delete, so each subcollection is
/// emptied in batches. See firestore.rules: every one of these deletes is
/// allowed for the owner (and covered by the rules tests).
class UserDataService {
  UserDataService({FirebaseFirestore? firestore, ImageStore? images})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _images = images ?? FirebaseImageStore();

  final FirebaseFirestore _firestore;
  final ImageStore _images;

  /// Subcollections of `users/{uid}`.
  static const List<String> subcollections = [
    'favourites',
    'quotations',
    'products',
    'settings',
  ];

  /// Storage folders owned by a user.
  static List<String> storageFolders(String uid) => [
    'user_profiles/$uid',
    'user_products/$uid',
  ];

  static const int _batchSize = 400;

  /// Deletes the user's files and documents. Throws if any part fails, so
  /// callers never treat a partial wipe as complete; it is safe to retry.
  Future<void> deleteAll(String uid) async {
    for (final folder in storageFolders(uid)) {
      await _images.deleteFolder(folder);
    }

    final userDoc = _firestore.collection('users').doc(uid);
    for (final name in subcollections) {
      await _deleteCollection(userDoc.collection(name));
    }
    await userDoc.delete();
  }

  Future<void> _deleteCollection(
    CollectionReference<Map<String, dynamic>> collection,
  ) async {
    while (true) {
      final snapshot = await collection.limit(_batchSize).get();
      if (snapshot.docs.isEmpty) return;

      final batch = _firestore.batch();
      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }
  }
}
