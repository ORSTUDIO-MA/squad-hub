import 'package:firebase_core/firebase_core.dart';

/// بدل هاد القيم باللي فـ Firebase Console > Project settings > Your apps (Web)
class DefaultFirebaseOptions {
  static const currentPlatform = FirebaseOptions(
    apiKey: 'REPLACE_ME',
    appId: '1:000000000000:web:0000000000000000',
    messagingSenderId: '000000000000',
    projectId: 'replace-me',
    authDomain: 'replace-me.firebaseapp.com',
    storageBucket: 'replace-me.appspot.com',
  );
}
