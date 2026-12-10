import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tag_tweaker/services/user_product_repository.dart';

import '../helpers/fakes.dart';
import '../helpers/fixtures.dart';

void main() {
  late FakeFirebaseFirestore db;
  late FakeImageStore images;
  late DateTime now;
  late UserProductRepository repo;

  DocumentReference<Map<String, dynamic>> productDoc(String uid, String id) =>
      db.collection('users').doc(uid).collection('products').doc(id);
  DocumentReference<Map<String, dynamic>> favouriteDoc(String uid, String id) =>
      db.collection('users').doc(uid).collection('favourites').doc(id);

  setUp(() {
    db = FakeFirebaseFirestore();
    images = FakeImageStore();
    now = DateTime(2026, 12, 10, 9);
    repo = UserProductRepository(
      firestore: db,
      images: images,
      clock: () => now,
    );
  });

  test('newId reserves distinct ids', () {
    expect(repo.newId('alice'), isNotEmpty);
    expect(repo.newId('alice'), isNot(repo.newId('alice')));
  });

  group('save', () {
    test('creates a product without a photo', () async {
      final id = repo.newId('alice');
      final saved = await repo.save('alice', makeProduct(id: id, price: 1499));

      final data = (await productDoc('alice', id).get()).data()!;
      expect(saved.id, id);
      expect(data['title'], 'Sony WH-1000XM6');
      expect(data['price'], 1499);
      expect((data['createdAt'] as Timestamp).toDate(), now);
      expect(images.files, isEmpty);
    });

    test('uploads the photo and points the product at it', () async {
      final saved = await repo.save(
        'alice',
        makeProduct(id: 'p1'),
        imageBytes: fakeJpeg,
      );

      final path = 'user_products/alice/p1/${now.millisecondsSinceEpoch}.jpg';
      expect(images.files.keys, [path]);
      expect(saved.thumbnail, FakeImageStore.urlFor(path));
      expect(saved.images, [FakeImageStore.urlFor(path)]);

      final data = (await productDoc('alice', 'p1').get()).data()!;
      expect(data['thumbnail'], FakeImageStore.urlFor(path));
    });

    test('editing keeps createdAt and replaces the old photo', () async {
      await repo.save('alice', makeProduct(id: 'p1'), imageBytes: fakeJpeg);
      final first = (await productDoc('alice', 'p1').get()).data()!;
      final oldUrl = first['thumbnail'] as String;

      now = now.add(const Duration(days: 3));
      await repo.save(
        'alice',
        makeProduct(id: 'p1', title: 'Renamed', price: 999),
        imageBytes: fakeJpeg,
      );

      final second = (await productDoc('alice', 'p1').get()).data()!;
      expect(second['title'], 'Renamed');
      expect(second['createdAt'], first['createdAt']);
      expect(second['thumbnail'], isNot(oldUrl));
      expect(images.deletedUrls, [oldUrl]);
    });

    test('editing without a new photo keeps the existing one', () async {
      await repo.save('alice', makeProduct(id: 'p1'), imageBytes: fakeJpeg);
      final url =
          (await productDoc('alice', 'p1').get()).data()!['thumbnail']
              as String;

      await repo.save(
        'alice',
        makeProduct(id: 'p1', title: 'Renamed', thumbnail: url),
      );

      expect(images.deletedUrls, isEmpty);
      expect(images.files, hasLength(1));
    });

    test('a failed upload writes nothing', () async {
      images.failUploads = true;
      await expectLater(
        repo.save('alice', makeProduct(id: 'p1'), imageBytes: fakeJpeg),
        throwsStateError,
      );
      expect((await productDoc('alice', 'p1').get()).exists, isFalse);
    });

    test('keeps a favourite snapshot in sync', () async {
      await repo.save('alice', makeProduct(id: 'p1', price: 100));
      await favouriteDoc(
        'alice',
        'p1',
      ).set(makeProduct(id: 'p1', price: 100).toMap());

      await repo.save('alice', makeProduct(id: 'p1', price: 250));

      expect((await favouriteDoc('alice', 'p1').get()).data()!['price'], 250);
    });

    test('does not create a favourite that was not there', () async {
      await repo.save('alice', makeProduct(id: 'p1'));
      expect((await favouriteDoc('alice', 'p1').get()).exists, isFalse);
    });
  });

  group('delete', () {
    test('removes the product, its favourite and its photos', () async {
      final saved = await repo.save(
        'alice',
        makeProduct(id: 'p1'),
        imageBytes: fakeJpeg,
      );
      await favouriteDoc('alice', 'p1').set(saved.toMap());

      await repo.delete('alice', saved);

      expect((await productDoc('alice', 'p1').get()).exists, isFalse);
      expect((await favouriteDoc('alice', 'p1').get()).exists, isFalse);
      expect(images.files, isEmpty);
    });

    test('works for a product without a photo', () async {
      final product = makeProduct(id: 'p1');
      await repo.save('alice', product);
      await repo.delete('alice', product);
      expect((await productDoc('alice', 'p1').get()).exists, isFalse);
      expect(images.deletedUrls, isEmpty);
    });
  });

  group('watch', () {
    test('streams newest first and only the owner products', () async {
      await repo.save('alice', makeProduct(id: 'old', title: 'Old'));
      now = now.add(const Duration(hours: 1));
      await repo.save('alice', makeProduct(id: 'new', title: 'New'));
      await repo.save('bob', makeProduct(id: 'b1', title: 'Bob item'));

      final products = await repo.watch('alice').first;
      expect(products.map((p) => p.title), ['New', 'Old']);
    });

    test('emits again when a product changes', () async {
      final stream = repo.watch('alice');
      final emissions = <List<String>>[];
      final sub = stream.listen(
        (l) => emissions.add(l.map((p) => p.title).toList()),
      );

      await repo.save('alice', makeProduct(id: 'p1', title: 'First'));
      await Future<void>.delayed(Duration.zero);
      await repo.save('alice', makeProduct(id: 'p1', title: 'Second'));
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();

      expect(emissions.last, ['Second']);
    });
  });
}
