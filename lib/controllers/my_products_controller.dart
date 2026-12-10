import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:tag_tweaker/controllers/favourites_controller.dart';
import 'package:tag_tweaker/models/product_model.dart';
import 'package:tag_tweaker/services/pricing_engine.dart';
import 'package:tag_tweaker/services/user_product_repository.dart';
import 'package:tag_tweaker/utils/product_validation.dart';
import 'package:tag_tweaker/widgets/custom_snackbar.dart';

/// Picks a product photo and returns its (already downscaled) JPEG bytes, or
/// null if the user backed out.
typedef PhotoPicker = Future<Uint8List?> Function();

/// State and actions for the merchant's own products.
class MyProductsController extends GetxController {
  MyProductsController({
    FirebaseAuth? auth,
    UserProductRepository? repository,
    PhotoPicker? photoPicker,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _repositoryOverride = repository,
       _photoPicker = photoPicker ?? _pickFromGallery;

  final FirebaseAuth _auth;
  final UserProductRepository? _repositoryOverride;
  final PhotoPicker _photoPicker;

  UserProductRepository get _repository =>
      _repositoryOverride ?? Get.find<UserProductRepository>();

  /// True while a save or delete is in flight (disables the form buttons).
  final RxBool isBusy = false.obs;

  String? get _uid => _auth.currentUser?.uid;

  /// Live stream of the signed-in user's products.
  Stream<List<Product>> watchProducts() {
    final uid = _uid;
    if (uid == null) return Stream.value(const []);
    return _repository.watch(uid);
  }

  /// Reserves an id for a new product.
  String? newProductId() {
    final uid = _uid;
    return uid == null ? null : _repository.newId(uid);
  }

  Future<Uint8List?> pickPhoto() => _photoPicker();

  /// Validates and saves a product. Returns the saved product, or null when
  /// the input is invalid or the save failed (the user has been told why).
  ///
  /// Pass [existing] to edit; omit it and pass [newId] to create.
  Future<Product?> save({
    Product? existing,
    String? newId,
    required String title,
    required String category,
    required String priceText,
    String brand = '',
    String description = '',
    Uint8List? photo,
  }) async {
    final uid = _uid;
    if (uid == null) {
      CustomSnackbar.showError(
        title: 'SIGN IN REQUIRED',
        message: 'Sign in to save products.',
      );
      return null;
    }
    final id = existing?.id ?? newId;
    if (id == null) return null;

    final errors = validateProductForm(
      title: title,
      category: category,
      priceText: priceText,
      brand: brand,
      description: description,
    );
    if (!errors.isValid) return null;

    final product =
        (existing ??
                Product(
                  id: id,
                  title: '',
                  price: 0,
                  rating: 0,
                  thumbnail: '',
                  images: const [],
                  category: category,
                  brand: '',
                  description: '',
                ))
            .copyWith(
              title: title.trim(),
              category: category,
              price: PricingEngine.parsePrice(priceText)!,
              brand: brand.trim().isEmpty ? 'Generic' : brand.trim(),
              description: description.trim(),
            );

    isBusy.value = true;
    try {
      final saved = await _repository.save(uid, product, imageBytes: photo);
      CustomSnackbar.showSuccess(
        title: existing == null ? 'PRODUCT ADDED' : 'PRODUCT UPDATED',
        message: saved.title,
      );
      return saved;
    } catch (e) {
      debugPrint('MyProductsController.save error: $e');
      CustomSnackbar.showError(
        title: 'NOT SAVED',
        message: 'Could not save the product. Check your connection and retry.',
      );
      return null;
    } finally {
      isBusy.value = false;
    }
  }

  /// Deletes [product] (and its quote entry and photos). Returns whether it
  /// succeeded.
  Future<bool> delete(Product product) async {
    final uid = _uid;
    if (uid == null) return false;

    isBusy.value = true;
    try {
      await _repository.delete(uid, product);
      if (Get.isRegistered<FavouritesController>()) {
        Get.find<FavouritesController>().forgetProduct(product.id);
      }
      CustomSnackbar.showSuccess(
        title: 'PRODUCT DELETED',
        message: product.title,
      );
      return true;
    } catch (e) {
      debugPrint('MyProductsController.delete error: $e');
      CustomSnackbar.showError(
        title: 'NOT DELETED',
        message: 'Could not delete the product. Check your connection.',
      );
      return false;
    } finally {
      isBusy.value = false;
    }
  }

  static Future<Uint8List?> _pickFromGallery() async {
    // Downscale on device: product photos are shown on phone-sized cards and
    // a full-resolution camera image only wastes upload time and storage.
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 80,
    );
    return image?.readAsBytes();
  }
}
