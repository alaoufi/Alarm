import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('APK distribution has no Google Play subscription integration', () {
    expect(File('lib/app.dart').readAsStringSync(),
        isNot(contains('SubscriptionGate')));
    expect(File('lib/main.dart').readAsStringSync(),
        isNot(contains('SubscriptionService')));
    expect(File('pubspec.yaml').readAsStringSync(),
        isNot(contains('in_app_purchase:')));
    expect(File('android/app/src/main/AndroidManifest.xml').readAsStringSync(),
        isNot(contains('com.android.vending.BILLING')));
  });
}
