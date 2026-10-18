import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        return windows;
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyCmMK3R_UkRRfcdoTQXcK1va9B1zfb9y40',
    appId: '1:118610332612:web:6606f3a17e883a34df7291',
    messagingSenderId: '118610332612',
    projectId: 'silencesync-39942',
    authDomain: 'silencesync-39942.firebaseapp.com',
    storageBucket: 'silencesync-39942.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCmMK3R_UkRRfcdoTQXcK1va9B1zfb9y40',
    appId: '1:118610332612:android:4aeda82100d12a39df7291',
    messagingSenderId: '118610332612',
    projectId: 'silencesync-39942',
    storageBucket: 'silencesync-39942.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyCmMK3R_UkRRfcdoTQXcK1va9B1zfb9y40',
    appId: '1:118610332612:ios:730a25dc5b8c938ddf7291',
    messagingSenderId: '118610332612',
    projectId: 'silencesync-39942',
    storageBucket: 'silencesync-39942.firebasestorage.app',
    iosBundleId: 'com.example.silencesync',
  );

  static const FirebaseOptions macos = FirebaseOptions(
    apiKey: 'AIzaSyCmMK3R_UkRRfcdoTQXcK1va9B1zfb9y40',
    appId: '1:118610332612:ios:730a25dc5b8c938ddf7291',
    messagingSenderId: '118610332612',
    projectId: 'silencesync-39942',
    storageBucket: 'silencesync-39942.firebasestorage.app',
    iosBundleId: 'com.example.silencesync',
  );

  static const FirebaseOptions windows = FirebaseOptions(
    apiKey: 'AIzaSyCmMK3R_UkRRfcdoTQXcK1va9B1zfb9y40',
    appId: '1:118610332612:web:449ce564752b7848df7291',
    messagingSenderId: '118610332612',
    projectId: 'silencesync-39942',
    authDomain: 'silencesync-39942.firebaseapp.com',
    storageBucket: 'silencesync-39942.firebasestorage.app',
  );
}
