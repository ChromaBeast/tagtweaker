import 'package:firebase_core/firebase_core.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tag_tweaker/controllers/authentication_controller.dart';
import 'package:tag_tweaker/controllers/favourites_controller.dart';
import 'package:tag_tweaker/controllers/navigation_controller.dart';
import 'package:tag_tweaker/controllers/product_controller.dart';
import 'package:tag_tweaker/firebase_options.dart';
import 'package:tag_tweaker/pages/splash_screen.dart';
import 'package:tag_tweaker/services/google_sign_in_service.dart';
import 'package:tag_tweaker/services/product_repository.dart';
import 'package:tag_tweaker/services/quotation_repository.dart';
import 'package:tag_tweaker/themes/dark_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  // await FirebaseAppCheck.instance.activate(
  //   webProvider: ReCaptchaV3Provider('recaptcha-v3-site-key'),
  //   androidProvider: AndroidProvider.playIntegrity,
  //   appleProvider: AppleProvider.appAttest,
  // );

  // Initialize Google Sign-In service (v7.2.0+)
  // serverClientId is required on Android - this is the Web Client ID from Firebase Console
  await GoogleSignInService.instance.initialize(
    serverClientId: '768847026435-1fapgf0eqqle6vds1sp4tjpi8ljibd31.apps.googleusercontent.com',
  );

  // Initialize GetX controllers
  Get.put(AuthenticationController());
  Get.put(NavigationController());
  Get.put(ProductRepository());
  Get.put(QuotationRepository());
  Get.put(ProductController());
  Get.put(FavouritesController());
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Tag Tweaker',
      // `get`'s GetMaterialApp is typed against the legacy flutter/material
      // ThemeData, so the material_ui theme and localizations are supplied
      // through the builder / delegates instead of the theme parameters.
      localizationsDelegates: [
        DefaultMaterialLocalizations.delegate,
        DefaultWidgetsLocalizations.delegate,
      ],
      builder: (context, child) => Theme(
        data: darkTheme,
        // Maps the material_ui theme/localizations back to the legacy
        // flutter/material types that GetX overlays (Get.snackbar) read.
        // ignore: deprecated_member_use
        child: MaterialUiCompatibilityBridge(
          child: child ?? const SizedBox.shrink(),
        ),
      ),
      home: const SplashScreen(),
    );
  }
}
