import 'package:flutter_test/flutter_test.dart';
import 'package:tag_tweaker/utils/product_validation.dart';

ProductFormErrors _validate({
  String title = 'Wireless headphones',
  String category = 'Audio',
  String price = '1499',
  String brand = '',
  String description = '',
}) => validateProductForm(
  title: title,
  category: category,
  priceText: price,
  brand: brand,
  description: description,
);

void main() {
  group('validateProductForm', () {
    test('accepts a complete product', () {
      expect(_validate().isValid, isTrue);
    });

    test('accepts optional fields left empty and formatted prices', () {
      expect(
        _validate(price: '1,499.50', brand: '', description: '').isValid,
        isTrue,
      );
    });

    test('requires a name and caps its length', () {
      expect(_validate(title: '   ').title, 'Enter a product name.');
      expect(_validate(title: 'x' * 101).title, contains('100 characters'));
      expect(_validate(title: 'x' * 100).title, isNull);
    });

    test('requires one of the known categories', () {
      expect(_validate(category: '').category, 'Choose a category.');
      expect(_validate(category: 'Furniture').category, 'Choose a category.');
    });

    test('price messages explain how to fix the input', () {
      expect(_validate(price: '').price, 'Enter a price.');
      expect(_validate(price: 'abc').price, contains('as a number'));
      expect(_validate(price: '-5').price, contains('as a number'));
      expect(_validate(price: '0').price, 'Enter a price above 0.');
      expect(_validate(price: '100000001').price, contains('below'));
      expect(_validate(price: '100000000').price, isNull);
    });

    test('caps brand and description length', () {
      expect(_validate(brand: 'x' * 51).brand, contains('50 characters'));
      expect(
        _validate(description: 'x' * 2001).description,
        contains('2000 characters'),
      );
    });

    test('reports every invalid field at once', () {
      final errors = _validate(title: '', category: '', price: '');
      expect(errors.isValid, isFalse);
      expect(errors.title, isNotNull);
      expect(errors.category, isNotNull);
      expect(errors.price, isNotNull);
    });
  });
}
