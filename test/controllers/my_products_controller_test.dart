import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:tag_tweaker/controllers/favourites_controller.dart';
import 'package:tag_tweaker/controllers/my_products_controller.dart';
import 'package:tag_tweaker/services/quotation_repository.dart';
import 'package:tag_tweaker/services/user_product_repository.dart';

import '../helpers/fakes.dart';

void main() {
  late FakeFirebaseFirestore db;
  late FakeImageStore images;
  late MockFirebaseAuth auth;
  late MyProductsController controller;

  Future<Map<String, dynamic>?> productData(WidgetTester t, String id) async {
    final snap = await t.runAsync(
      () => db
          .collection('users')
          .doc('alice')
          .collection('products')
          .doc(id)
          .get(),
    );
    return snap!.data();
  }

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(const GetMaterialApp(home: SizedBox()));
  }

  setUp(() {
    Get.testMode = true;
    db = FakeFirebaseFirestore();
    images = FakeImageStore();
    auth = MockFirebaseAuth(signedIn: true, mockUser: MockUser(uid: 'alice'));
    controller = MyProductsController(
      auth: auth,
      repository: UserProductRepository(firestore: db, images: images),
      photoPicker: () async => fakeJpeg,
    );
  });

  tearDown(Get.reset);

  testWidgets('saves a valid new product with defaults', (tester) async {
    await pumpApp(tester);

    final saved = await tester.runAsync(
      () => controller.save(
        newId: 'n1',
        title: '  Wireless headphones ',
        category: 'Audio',
        priceText: '1,499',
      ),
    );

    expect(saved, isNotNull);
    final data = await productData(tester, 'n1');
    expect(data!['title'], 'Wireless headphones');
    expect(data['price'], 1499);
    expect(data['brand'], 'Generic');
    expect(data['category'], 'Audio');
    expect(controller.isBusy.value, isFalse);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('uploads the photo when one is given', (tester) async {
    await pumpApp(tester);

    final saved = await tester.runAsync(
      () => controller.save(
        newId: 'n1',
        title: 'Lamp',
        category: 'Accessories',
        priceText: '299',
        photo: fakeJpeg,
      ),
    );

    expect(saved!.thumbnail, startsWith('https://'));
    expect(images.files.keys.single, startsWith('user_products/alice/n1/'));
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('editing changes fields on the existing product', (tester) async {
    await pumpApp(tester);
    final created = await tester.runAsync(
      () => controller.save(
        newId: 'n1',
        title: 'Lamp',
        category: 'Accessories',
        priceText: '299',
        brand: 'Acme',
      ),
    );

    final edited = await tester.runAsync(
      () => controller.save(
        existing: created,
        title: 'Desk lamp',
        category: 'Accessories',
        priceText: '349.50',
        brand: 'Acme',
      ),
    );

    expect(edited!.id, 'n1');
    final data = await productData(tester, 'n1');
    expect(data!['title'], 'Desk lamp');
    expect(data['price'], 349.5);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('invalid input saves nothing and returns null', (tester) async {
    await pumpApp(tester);

    final saved = await tester.runAsync(
      () => controller.save(
        newId: 'n1',
        title: '',
        category: 'Audio',
        priceText: 'abc',
      ),
    );

    expect(saved, isNull);
    expect(await productData(tester, 'n1'), isNull);
  });

  testWidgets('a failed upload reports an error and saves nothing', (
    tester,
  ) async {
    await pumpApp(tester);
    images.failUploads = true;

    final saved = await tester.runAsync(
      () => controller.save(
        newId: 'n1',
        title: 'Lamp',
        category: 'Accessories',
        priceText: '299',
        photo: fakeJpeg,
      ),
    );

    expect(saved, isNull);
    expect(controller.isBusy.value, isFalse);
    expect(await productData(tester, 'n1'), isNull);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('signed-out users cannot save', (tester) async {
    await pumpApp(tester);
    await auth.signOut();

    final saved = await tester.runAsync(
      () => controller.save(
        newId: 'n1',
        title: 'Lamp',
        category: 'Accessories',
        priceText: '299',
      ),
    );

    expect(saved, isNull);
    expect(controller.newProductId(), isNull);
    expect(await controller.watchProducts().first, isEmpty);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('delete removes the product and forgets its quote entry', (
    tester,
  ) async {
    await pumpApp(tester);
    final quotes = QuotationRepository(firestore: db);
    final favourites = FavouritesController(
      auth: auth,
      firestore: db,
      quotations: quotes,
    );
    Get.put(favourites);

    final product = await tester.runAsync(
      () => controller.save(
        newId: 'n1',
        title: 'Lamp',
        category: 'Accessories',
        priceText: '299',
      ),
    );
    favourites.favouriteIds.add('n1');
    favourites.updatePrice('n1', '250');

    final ok = await tester.runAsync(() => controller.delete(product!));

    expect(ok, isTrue);
    expect(await productData(tester, 'n1'), isNull);
    expect(favourites.isFavourite('n1'), isFalse);
    expect(favourites.getPrice('n1', 'none'), 'none');
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  test('pickPhoto delegates to the injected picker', () async {
    expect(await controller.pickPhoto(), fakeJpeg);
  });
}
