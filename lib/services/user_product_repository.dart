import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import 'package:tag_tweaker/models/product_model.dart';
import 'package:tag_tweaker/services/image_store.dart';

/// A merchant's own products, stored privately under
/// `users/{uid}/products/{productId}` with photos in
/// `user_products/{uid}/{productId}/` (see firestore.rules / storage.rules).
///
/// The shared sample catalog stays read-only; own products are merged into
/// quotes through the same favourites mechanism.
class UserProductRepository extends GetxService {
  UserProductRepository({
    FirebaseFirestore? firestore,
    ImageStore? images,
    DateTime Function()? clock,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _images = images ?? FirebaseImageStore(),
       _clock = clock ?? DateTime.now;

  final FirebaseFirestore _firestore;
  final ImageStore _images;
  final DateTime Function() _clock;

  /// Upper bound on products streamed into the list screen.
  static const int listLimit = 200;

  CollectionReference<Map<String, dynamic>> _products(String uid) =>
      _firestore.collection('users').doc(uid).collection('products');

  DocumentReference<Map<String, dynamic>> _favourite(String uid, String id) =>
      _firestore.collection('users').doc(uid).collection('favourites').doc(id);

  /// Reserves an id for a product that has not been saved yet, so its photo
  /// can be uploaded under the final id.
  String newId(String uid) => _products(uid).doc().id;

  /// Newest-first stream of the user's products.
  Stream<List<Product>> watch(String uid) {
    return _products(uid)
        .orderBy('createdAt', descending: true)
        .limit(listLimit)
        .snapshots()
        .map((s) => s.docs.map(Product.fromSnapshot).toList());
  }

  /// Creates or updates [product]. When [imageBytes] is given it becomes the
  /// product's photo and the previous photo is deleted. A favourite snapshot
  /// of the product (if the user added it to a quote) is kept in sync.
  Future<Product> save(
    String uid,
    Product product, {
    Uint8List? imageBytes,
  }) async {
    final ref = _products(uid).doc(product.id);
    final existing = await ref.get();
    final previousThumb = existing.data()?['thumbnail']?.toString() ?? '';

    var toSave = product;
    String? uploadedUrl;
    if (imageBytes != null) {
      uploadedUrl = await _images.upload(
        'user_products/$uid/${product.id}/${_clock().millisecondsSinceEpoch}.jpg',
        imageBytes,
        'image/jpeg',
      );
      toSave = product.copyWith(thumbnail: uploadedUrl, images: [uploadedUrl]);
    }

    try {
      final favRef = _favourite(uid, product.id);
      final isFavourite = (await favRef.get()).exists;

      final batch = _firestore.batch();
      batch.set(ref, {
        ...toSave.toMap(),
        // createdAt is set once and then preserved (the rules forbid edits).
        'createdAt': existing.exists
            ? existing.data()!['createdAt']
            : Timestamp.fromDate(_clock()),
      });
      if (isFavourite) batch.set(favRef, toSave.toMap());
      await batch.commit();
    } catch (_) {
      // Don't leave an orphaned upload behind when the write fails.
      if (uploadedUrl != null) await _images.deleteByUrl(uploadedUrl);
      rethrow;
    }

    if (uploadedUrl != null && previousThumb.isNotEmpty) {
      await _images.deleteByUrl(previousThumb);
    }
    return toSave;
  }

  /// Deletes [product], its favourite snapshot and its photos.
  Future<void> delete(String uid, Product product) async {
    final batch = _firestore.batch();
    batch.delete(_products(uid).doc(product.id));
    batch.delete(_favourite(uid, product.id));
    await batch.commit();

    for (final url in {product.thumbnail, ...product.images}) {
      if (url.isNotEmpty) await _images.deleteByUrl(url);
    }
  }
}
