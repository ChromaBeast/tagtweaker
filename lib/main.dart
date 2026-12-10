import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:tag_tweaker/controllers/authentication_controller.dart';
import 'package:tag_tweaker/controllers/favourites_controller.dart';
import 'package:tag_tweaker/controllers/my_products_controller.dart';
import 'package:tag_tweaker/controllers/navigation_controller.dart';
import 'package:tag_tweaker/controllers/product_controller.dart';
import 'package:tag_tweaker/firebase_options.dart';
import 'package:tag_tweaker/pages/splash_screen.dart';
import 'package:tag_tweaker/services/google_sign_in_service.dart';
import 'package:tag_tweaker/services/product_repository.dart';
import 'package:tag_tweaker/services/quotation_repository.dart';
import 'package:tag_tweaker/services/user_product_repository.dart';
import 'package:tag_tweaker/themes/dark_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await _activateAppCheck();

  // Initialize Google Sign-In service (v7.2.0+)
  // serverClientId is required on Android - this is the Web Client ID from Firebase Console
  await GoogleSignInService.instance.initialize(
    serverClientId:
        '768847026435-1fapgf0eqqle6vds1sp4tjpi8ljibd31.apps.googleusercontent.com',
  );

  // Initialize GetX controllers
  Get.put(AuthenticationController());
  Get.put(NavigationController());
  Get.put(ProductRepository());
  Get.put(QuotationRepository());
  Get.put(UserProductRepository());
  Get.put(ProductController());
  Get.put(FavouritesController());
  Get.put(MyProductsController());
  runApp(const MyApp());
}

/// Attests that requests come from the genuine app (Play Integrity on Android,
/// App Attest/DeviceCheck on Apple). Failure must never block startup; the
/// backend decides whether unattested traffic is rejected (console toggle).
Future<void> _activateAppCheck() async {
  if (kIsWeb) return;
  final platform = defaultTargetPlatform;
  if (platform != TargetPlatform.android && platform != TargetPlatform.iOS) {
    return;
  }
  try {
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode
          ? const AndroidDebugProvider()
          : const AndroidPlayIntegrityProvider(),
      providerApple: kDebugMode
          ? const AppleDebugProvider()
          : const AppleAppAttestWithDeviceCheckFallbackProvider(),
    );
  } on Object catch (e) {
    debugPrint('App Check activation failed: $e');
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Tag Tweaker',
      themeMode: ThemeMode.dark,
      darkTheme: darkTheme,
      home: const SplashScreen(),
    );
  }
}
