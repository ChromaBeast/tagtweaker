import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tag_tweaker/services/account_deletion_service.dart';
import 'package:tag_tweaker/services/user_data_service.dart';

import '../helpers/fakes.dart';
import '../helpers/fixtures.dart';

/// firebase_auth_mocks does not sign the user out on delete(), so record it.
// ignore: must_be_immutable
class _RecordingUser extends MockUser {
  _RecordingUser({super.isAnonymous}) : super(uid: 'alice');

  bool deleted = false;

  @override
  Future<void> delete() async {
    deleted = true;
    await super.delete();
  }
}

void main() {
  late FakeFirebaseFirestore db;
  late _RecordingUser user;
  late FakeImageStore images;
  late int credentialPrompts;

  AuthCredential credential() =>
      GoogleAuthProvider.credential(idToken: 'token');

  AccountDeletionService build(
    MockFirebaseAuth auth, {
    Future<AuthCredential> Function()? provider,
  }) => AccountDeletionService(
    auth: auth,
    userData: UserDataService(firestore: db, images: images),
    credentialProvider:
        provider ??
        () async {
          credentialPrompts++;
          return credential();
        },
  );

  MockFirebaseAuth signedIn({bool anonymous = false}) {
    user = _RecordingUser(isAnonymous: anonymous);
    return MockFirebaseAuth(signedIn: true, mockUser: user);
  }

  Future<void> seed() async {
    final user = db.collection('users').doc('alice');
    await user.set({'displayName': 'Alice'});
    await user.collection('favourites').doc('p1').set(makeProduct().toMap());
    await user.collection('quotations').doc('q1').set({'clientName': 'Acme'});
    await user.collection('settings').doc('pricing').set({'taxPercent': 18});
    images.files['user_products/alice/p1/1.jpg'] = fakeJpeg;
    // Another user whose data must survive.
    await db.collection('users').doc('bob').set({'displayName': 'Bob'});
  }

  Future<bool> aliceHasData() async =>
      (await db.collection('users').doc('alice').get()).exists ||
      (await db.collection('users').doc('alice').collection('quotations').get())
          .docs
          .isNotEmpty;

  setUp(() {
    db = FakeFirebaseFirestore();
    images = FakeImageStore();
    credentialPrompts = 0;
  });

  test('deletes data, photos and the account for a Google user', () async {
    await seed();
    final auth = signedIn();

    await build(auth).deleteCurrentAccount();

    expect(credentialPrompts, 1);
    expect(await aliceHasData(), isFalse);
    expect(images.files, isEmpty);
    expect(user.deleted, isTrue);
    expect((await db.collection('users').doc('bob').get()).exists, isTrue);
  });

  test('guests are deleted without a Google prompt', () async {
    await seed();
    final auth = signedIn(anonymous: true);

    await build(auth).deleteCurrentAccount();

    expect(credentialPrompts, 0);
    expect(await aliceHasData(), isFalse);
    expect(user.deleted, isTrue);
  });

  test('a cancelled Google prompt deletes nothing', () async {
    await seed();
    final auth = signedIn();

    await expectLater(
      build(
        auth,
        provider: () async => throw StateError('cancelled'),
      ).deleteCurrentAccount(),
      throwsA(
        isA<AccountDeletionFailure>().having(
          (e) => e.message,
          'message',
          contains('Nothing was deleted'),
        ),
      ),
    );

    expect(await aliceHasData(), isTrue);
    expect(images.files, isNotEmpty);
    expect(user.deleted, isFalse);
  });

  test('a data failure keeps the account and the data intact', () async {
    await seed();
    final auth = signedIn();
    images.failFolderDeletes = true;

    await expectLater(
      build(auth).deleteCurrentAccount(),
      throwsA(
        isA<AccountDeletionFailure>()
            .having((e) => e.message, 'message', contains('still active'))
            .having((e) => e.dataDeleted, 'dataDeleted', isFalse),
      ),
    );

    expect(await aliceHasData(), isTrue);
    expect(user.deleted, isFalse);
  });

  test('can be retried after a failure', () async {
    await seed();
    final auth = signedIn();
    images.failFolderDeletes = true;
    await expectLater(
      build(auth).deleteCurrentAccount(),
      throwsA(isA<AccountDeletionFailure>()),
    );

    images.failFolderDeletes = false;
    await build(auth).deleteCurrentAccount();

    expect(await aliceHasData(), isFalse);
    expect(user.deleted, isTrue);
  });

  test('signed-out users get a clear error', () async {
    await expectLater(
      build(MockFirebaseAuth()).deleteCurrentAccount(),
      throwsA(
        isA<AccountDeletionFailure>().having(
          (e) => e.message,
          'message',
          'You are not signed in.',
        ),
      ),
    );
  });
}
