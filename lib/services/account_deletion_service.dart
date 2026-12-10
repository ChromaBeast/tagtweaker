import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:tag_tweaker/services/google_sign_in_service.dart';
import 'package:tag_tweaker/services/user_data_service.dart';

/// A deletion problem with a message that is safe to show the user.
class AccountDeletionFailure implements Exception {
  final String message;

  /// Whether the user's data was already erased before the failure. When it
  /// was, retrying finishes the job.
  final bool dataDeleted;

  const AccountDeletionFailure(this.message, {this.dataDeleted = false});

  @override
  String toString() => message;
}

/// Permanently deletes the signed-in user's account and all of their data.
///
/// Order matters: Google users re-authenticate first (Firebase requires a
/// recent login to delete an account), so a failed or cancelled prompt never
/// leaves someone with erased data and a live account. Data is erased before
/// the auth user because the security rules need an authenticated owner.
class AccountDeletionService {
  AccountDeletionService({
    FirebaseAuth? auth,
    UserDataService? userData,
    Future<AuthCredential> Function()? credentialProvider,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _userData = userData ?? UserDataService(),
       _credentialProvider =
           credentialProvider ??
           GoogleSignInService.instance.getGoogleCredential;

  final FirebaseAuth _auth;
  final UserDataService _userData;
  final Future<AuthCredential> Function() _credentialProvider;

  Future<void> deleteCurrentAccount() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AccountDeletionFailure('You are not signed in.');
    }

    // Step 1: prove it is really them (guests have no credential to prove).
    if (!user.isAnonymous) {
      final AuthCredential credential;
      try {
        credential = await _credentialProvider();
      } catch (e) {
        debugPrint('AccountDeletionService: credential prompt failed: $e');
        throw const AccountDeletionFailure(
          'Confirm your Google account to delete your account. '
          'Nothing was deleted.',
        );
      }
      try {
        await user.reauthenticateWithCredential(credential);
      } on FirebaseAuthException catch (e) {
        throw AccountDeletionFailure(_reauthMessage(e));
      }
    }

    // Step 2: erase data.
    try {
      await _userData.deleteAll(user.uid);
    } catch (e) {
      debugPrint('AccountDeletionService: data deletion failed: $e');
      throw const AccountDeletionFailure(
        'Could not delete your data. Check your connection and try again. '
        'Your account is still active.',
      );
    }

    // Step 3: remove the account itself.
    try {
      await user.delete();
    } catch (e) {
      debugPrint('AccountDeletionService: user.delete failed: $e');
      throw const AccountDeletionFailure(
        'Your data was deleted but the account could not be removed. '
        'Try again to finish.',
        dataDeleted: true,
      );
    }
  }

  static String _reauthMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-mismatch':
      case 'wrong-password':
        return 'That is not the account you are signed in with. '
            'Choose the same Google account. Nothing was deleted.';
      case 'network-request-failed':
        return 'No connection. Check your internet and try again. '
            'Nothing was deleted.';
      default:
        return 'Could not confirm your identity. Nothing was deleted.';
    }
  }
}
