import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tag_tweaker/services/user_data_service.dart';

import '../helpers/fakes.dart';
import '../helpers/fixtures.dart';

void main() {
  late FakeFirebaseFirestore db;
  late FakeImageStore images;
  late UserDataService service;

  Future<void> seedUser(String uid, {int favourites = 2}) async {
    final user = db.collection('users').doc(uid);
    await user.set({'displayName': uid});
    for (var i = 0; i < favourites; i++) {
      await user
          .collection('favourites')
          .doc('f$i')
          .set(makeProduct(id: 'f$i').toMap());
    }
    await user.collection('quotations').doc('q1').set({'clientName': 'Acme'});
    await user
        .collection('products')
        .doc('p1')
        .set(makeProduct(id: 'p1').toMap());
    await user.collection('settings').doc('pricing').set({'markupPercent': 10});
  }

  Future<int> countDocs(String uid) async {
    var total = (await db.collection('users').doc(uid).get()).exists ? 1 : 0;
    for (final name in UserDataService.subcollections) {
      total += (await db.collection('users').doc(uid).collection(name).get())
          .docs
          .length;
    }
    return total;
  }

  setUp(() {
    db = FakeFirebaseFirestore();
    images = FakeImageStore();
    service = UserDataService(firestore: db, images: images);
  });

  test('deletes every document of the user', () async {
    await seedUser('alice');
    expect(await countDocs('alice'), 6);

    await service.deleteAll('alice');

    expect(await countDocs('alice'), 0);
  });

  test('leaves other users untouched', () async {
    await seedUser('alice');
    await seedUser('bob');

    await service.deleteAll('alice');

    expect(await countDocs('bob'), 6);
  });

  test('deletes collections larger than one batch', () async {
    await seedUser('alice', favourites: 950);

    await service.deleteAll('alice');

    expect(await countDocs('alice'), 0);
  });

  test('deletes the profile and product photo folders', () async {
    images.files['user_profiles/alice/1.jpg'] = fakeJpeg;
    images.files['user_products/alice/p1/1.jpg'] = fakeJpeg;
    images.files['user_products/bob/p1/1.jpg'] = fakeJpeg;

    await service.deleteAll('alice');

    expect(images.deletedFolders, [
      'user_profiles/alice',
      'user_products/alice',
    ]);
    expect(images.files.keys, ['user_products/bob/p1/1.jpg']);
  });

  test('works for a user with no data at all', () async {
    await service.deleteAll('ghost');
    expect(await countDocs('ghost'), 0);
  });

  test('a storage failure aborts before any document is removed', () async {
    await seedUser('alice');
    images.failFolderDeletes = true;

    await expectLater(service.deleteAll('alice'), throwsStateError);

    expect(await countDocs('alice'), 6);
  });

  test('can be retried after a failure', () async {
    await seedUser('alice');
    images.failFolderDeletes = true;
    await expectLater(service.deleteAll('alice'), throwsStateError);

    images.failFolderDeletes = false;
    await service.deleteAll('alice');

    expect(await countDocs('alice'), 0);
  });
}
