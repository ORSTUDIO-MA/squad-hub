import 'package:firebase_core/firebase_core.dart';

/// إعدادات الويب (ماشي سرية؛ الحماية من firestore.rules)
class DefaultFirebaseOptions {
  static const currentPlatform = FirebaseOptions(
    apiKey: 'AIzaSyDEAwFcNiSBh4XqAJImaJ38dbGM2AmGeZw',
    appId: '1:132943319627:web:3a9a129cf1e8d9cc9633ce',
    messagingSenderId: '132943319627',
    projectId: 'squad-hub-bdfad',
    authDomain: 'squad-hub-bdfad.firebaseapp.com',
    storageBucket: 'squad-hub-bdfad.firebasestorage.app',
  );
}
