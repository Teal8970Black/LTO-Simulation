import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../screens/login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LTO Final AppDev Project',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: const LoginScreen(),
    );
  }
}




//hashing - to the password, you can use the crypto package to hash the password before storing it in the database. This is a good practice for security reasons. Here's how you can modify the registerUser method to hash the password:
// import 'package:crypto/crypto.dart';
// String hashedPassword = sha256.convert(utf8.encode(password)).toString();
// and then store hashedPassword instead of the plain password in the database.