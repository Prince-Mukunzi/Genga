import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

abstract final class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => switch (defaultTargetPlatform) {
    TargetPlatform.iOS => ios,
    TargetPlatform.android => android,
    _ => throw UnsupportedError('Genga only ships on iOS and Android'),
  };

  static const android = FirebaseOptions(
    apiKey: 'AIzaSyCiogbXMdbtsEju8ZAkCRqJfv7pIVmXoBA',
    appId: '1:495734359941:android:84760f404286bcd63de6ec',
    messagingSenderId: '495734359941',
    projectId: 'genga-rw',
    storageBucket: 'genga-rw.firebasestorage.app',
  );

  static const ios = FirebaseOptions(
    apiKey: 'AIzaSyAiShZvnVuu-O2GHFGPb4ff9sTQ03C7rXE',
    appId: '1:495734359941:ios:162fbb1bd70288263de6ec',
    messagingSenderId: '495734359941',
    projectId: 'genga-rw',
    storageBucket: 'genga-rw.firebasestorage.app',
    iosBundleId: 'com.example.genga',
  );
}
