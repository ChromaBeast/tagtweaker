import 'package:tag_tweaker/models/product_model.dart';
import 'package:tag_tweaker/services/pricing_engine.dart';

/// Field limits for merchant-entered products. Keep in sync with the
/// `validUserProduct` function in firestore.rules (which is deliberately a
/// little looser, so a client bug never turns into a rejected write).
class ProductLimits {
  const ProductLimits._();

  static const int titleMax = 100;
  static const int brandMax = 50;
  static const int descriptionMax = 2000;
  static const double priceMax = 100000000; // ₹10 crore
}

/// Per-field validation messages; a null entry means the field is valid.
class ProductFormErrors {
  final String? title;
  final String? category;
  final String? price;
  final String? brand;
  final String? description;

  const ProductFormErrors({
    this.title,
    this.category,
    this.price,
    this.brand,
    this.description,
  });

  bool get isValid =>
      title == null &&
      category == null &&
      price == null &&
      brand == null &&
      description == null;
}

/// Validates raw form input. Messages say how to fix the problem.
ProductFormErrors validateProductForm({
  required String title,
  required String category,
  required String priceText,
  String brand = '',
  String description = '',
}) {
  final trimmedTitle = title.trim();
  final parsedPrice = PricingEngine.parsePrice(priceText);

  return ProductFormErrors(
    title: trimmedTitle.isEmpty
        ? 'Enter a product name.'
        : trimmedTitle.length > ProductLimits.titleMax
        ? 'Shorten the name to ${ProductLimits.titleMax} characters or fewer.'
        : null,
    category: Product.categories.contains(category)
        ? null
        : 'Choose a category.',
    price: priceText.trim().isEmpty
        ? 'Enter a price.'
        : parsedPrice == null
        ? 'Enter the price as a number, like 1499 or 1499.50.'
        : parsedPrice <= 0
        ? 'Enter a price above 0.'
        : parsedPrice > ProductLimits.priceMax
        ? 'Enter a price below ₹10,00,00,000.'
        : null,
    brand: brand.trim().length > ProductLimits.brandMax
        ? 'Shorten the brand to ${ProductLimits.brandMax} characters or fewer.'
        : null,
    description: description.trim().length > ProductLimits.descriptionMax
        ? 'Shorten the description to ${ProductLimits.descriptionMax} '
              'characters or fewer.'
        : null,
  );
}
