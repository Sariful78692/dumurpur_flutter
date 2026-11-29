import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Public Firebase client identifiers for the existing Dumurpur project.
/// Private service-account credentials must never be placed in this app.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return const FirebaseOptions(
        apiKey: 'AIzaSyCEO8XqHwLyeFI-r6gJsct1oDCU8vU6ii0',
        appId: '1:1084153146828:web:42e6d6464abe8ddb884169',
        messagingSenderId: '1084153146828',
        projectId: 'dumurpur-dorbar-sharif',
        authDomain: 'dumurpur-dorbar-sharif.firebaseapp.com',
        storageBucket: 'dumurpur-dorbar-sharif.firebasestorage.app',
      );
    }
    return const FirebaseOptions(
      apiKey: 'AIzaSyCEO8XqHwLyeFI-r6gJsct1oDCU8vU6ii0',
      appId: '1:1084153146828:android:42e6d6464abe8ddb884169',
      messagingSenderId: '1084153146828',
      projectId: 'dumurpur-dorbar-sharif',
      storageBucket: 'dumurpur-dorbar-sharif.firebasestorage.app',
    );
  }
}
