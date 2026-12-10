import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:tag_tweaker/controllers/my_products_controller.dart';
import 'package:tag_tweaker/pages/ui/product_form_page.dart';
import 'package:tag_tweaker/services/user_product_repository.dart';

import '../helpers/fakes.dart';

void main() {
  late FakeFirebaseFirestore db;

  setUp(() {
    Get.testMode = true;
    db = FakeFirebaseFirestore();
    Get.put(
      MyProductsController(
        auth: MockFirebaseAuth(
          signedIn: true,
          mockUser: MockUser(uid: 'alice'),
        ),
        repository: UserProductRepository(
          firestore: db,
          images: FakeImageStore(),
        ),
        photoPicker: () async => fakeJpeg,
      ),
    );
  });

  tearDown(Get.reset);

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const GetMaterialApp(home: ProductFormPage()));
    await tester.pump();
  }

  testWidgets('empty submit shows errors and clears them on typing', (
    tester,
  ) async {
    await open(tester);

    await tester.ensureVisible(find.byKey(const Key('saveProduct')));
    await tester.tap(find.byKey(const Key('saveProduct')));
    await tester.pump();
    const emptyMsg = 'Enter a product name.';
    expect(find.text(emptyMsg), findsOneWidget);

    await tester.enterText(find.byKey(const Key('titleField')), 'Lamp');
    await tester.pump();
    expect(find.text(emptyMsg), findsNothing);
  });

  testWidgets('a valid form saves to Firestore and closes', (tester) async {
    await open(tester);

    await tester.enterText(find.byKey(const Key('titleField')), 'Desk lamp');
    await tester.enterText(find.byKey(const Key('priceField')), '499');
    await tester.ensureVisible(find.byKey(const Key('category_Audio')));
    await tester.tap(find.byKey(const Key('category_Audio')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('saveProduct')));
    await tester.tap(find.byKey(const Key('saveProduct')));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle(const Duration(seconds: 5));

    final snap = await tester.runAsync(
      () => db.collection('users').doc('alice').collection('products').get(),
    );
    expect(snap!.docs, hasLength(1));
    expect(snap.docs.single.data()['title'], 'Desk lamp');
  });
}
