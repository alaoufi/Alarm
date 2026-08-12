# Remove Google Play Subscription Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship an APK-only Alerts application with no Google Play purchase prompt, trial, or billing dependency.

**Architecture:** The subscription gate will be removed from the root widget and from startup initialization, leaving the mandatory-update gate followed directly by the existing app-lock gate. Billing UI and service files become unreachable and will be deleted; Android and Flutter package declarations will be cleaned up.

**Tech Stack:** Flutter/Dart, Android manifest, `flutter_test`.

---

### Task 1: Guard the APK-only distribution contract

**Files:**
- Create: `test/subscription_removal_test.dart`
- Test: `test/subscription_removal_test.dart`

- [ ] **Step 1: Write the failing regression test**

```dart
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
```

- [ ] **Step 2: Run the regression test to verify it fails**

Run: `flutter test test/subscription_removal_test.dart`

Expected: FAIL because the existing root widget still contains `SubscriptionGate`.

### Task 2: Remove the subscription path

**Files:**
- Modify: `lib/app.dart`
- Modify: `lib/main.dart`
- Modify: `lib/features/reminders/reminders_screen.dart`
- Modify: `pubspec.yaml`
- Modify: `android/app/src/main/AndroidManifest.xml`
- Modify: `store/PLAY_CHECKLIST.md`
- Delete: `lib/services/subscription_service.dart`
- Delete: `lib/features/subscription/subscription_gate.dart`
- Delete: `lib/features/subscription/paywall_screen.dart`

- [ ] **Step 1: Remove the root and startup references**

```dart
// lib/app.dart
home: const ForceUpdateGate(child: AppLockGate()),

// lib/main.dart
// Delete the SubscriptionService initialization block.
```

- [ ] **Step 2: Remove the reminders entry point and billing declarations**

```dart
// Delete the paywall import and its settings row from reminders_screen.dart.
// Delete `in_app_purchase: ^3.2.0` from pubspec.yaml.
// Delete `com.android.vending.BILLING` from AndroidManifest.xml.
```

- [ ] **Step 3: Delete unreachable subscription UI and service files**

```text
lib/services/subscription_service.dart
lib/features/subscription/subscription_gate.dart
lib/features/subscription/paywall_screen.dart
```

- [ ] **Step 4: Remove the Play Billing checklist item**

```markdown
Delete the checklist bullet that claims the Android billing permission is present.
```

### Task 3: Verify and record the change

**Files:**
- Modify: `pubspec.lock`
- Test: `test/subscription_removal_test.dart`

- [ ] **Step 1: Restore Flutter package resolution**

Run: `flutter pub get`

Expected: success and `pubspec.lock` no longer lists `in_app_purchase` packages.

- [ ] **Step 2: Run formatting and the focused regression test**

Run: `dart format lib/app.dart lib/main.dart lib/features/reminders/reminders_screen.dart test/subscription_removal_test.dart && flutter test test/subscription_removal_test.dart`

Expected: formatter reports no remaining changes and the test passes.

- [ ] **Step 3: Run the full quality gate**

Run: `flutter analyze && flutter test`

Expected: both commands exit successfully.

- [ ] **Step 4: Confirm no residual billing integration remains**

Run: `rg -n "SubscriptionService|SubscriptionGate|PaywallScreen|in_app_purchase|com.android.vending.BILLING" . --glob '!docs/**'`

Expected: no results except the regression test assertions, which deliberately name the forbidden strings.
