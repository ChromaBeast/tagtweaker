# Play Store launch checklist

Everything in the repo that Google Play requires is in place; the items below
need **your** accounts and decisions.

## Already done in the code
- In-app account deletion (Profile → Delete account) removing Auth, Firestore and Storage data.
- Privacy policy and deletion-instructions pages in `docs/`.
- Merchants can add their own products and photos (no reliance on the sample catalogue).
- Firebase App Check (Play Integrity) activated at startup.
- `.aab` built in CI (artifact) and attached to tagged releases.

## You need to do
1. **Publish `docs/`**: GitHub → Settings → Pages → Deploy from branch → `/docs`. Your URLs become
   `https://chromabeast.github.io/tagtweaker/privacy.html` and `.../delete-account.html`.
2. **Add a contact email** to `docs/privacy.html` if you want one besides GitHub Issues.
3. **App Check**: in the Firebase console register the app under App Check → Play Integrity, add your
   release SHA-256 (Play App Signing certificate too), test, then switch on enforcement for Firestore and Storage.
4. **Deploy rules**: `firebase deploy --only firestore:rules,storage`.
5. **Release signing secrets** (for `release.yml`): `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`. Tag `v1.2.0` to build.
6. **Play Console forms** (verify current wording in the console):
   - *Privacy policy URL*: the Pages URL above. *Account deletion URL*: the delete-account page.
   - *Data safety*: collected: name, email, user IDs, photos, user-generated content (quotations/products); purpose: app functionality and account management; encrypted in transit; users can request deletion; not shared; no ads/analytics.
   - *Content rating* questionnaire, *target audience* (not children), *ads*: none.
7. **Testing track**: new personal developer accounts must run a closed test with roughly 12 testers for 14 days before production (check the current requirement in Play Console help).
8. **Store listing**: icon, feature graphic, screenshots. The sample catalogue uses third-party brand names and Unsplash photos; consider using only your own products in screenshots.

## Not included
- Crash reporting (e.g. Crashlytics).
- Camera capture for product photos (gallery only).
