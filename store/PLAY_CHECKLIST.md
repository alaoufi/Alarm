# APK direct distribution checklist (Alerts)

This project is distributed as a direct APK. It does not use Google Play Billing,
subscriptions, free trials, or in-app purchases.

## Release build

1. Update the version in `pubspec.yaml`.
2. Build the signed release APK:

```text
flutter build apk --release
```

3. Verify the package metadata and signature before sharing the APK.
4. Publish the APK and its release notes together.

## User-facing material

- App name: **Alerts**
- Package ID: `com.alaoufi.alarm`
- Arabic listing: `store/listing_ar.md`
- English listing: `store/listing_en.md`
- Privacy policy: `store/PRIVACY_POLICY.md`
- Release notes: `store/release_notes.md`

## Final checks

- [ ] Version was increased for this release.
- [ ] Release APK is signed and its metadata was verified.
- [ ] The app opens without a purchase or subscription prompt.
- [ ] Release notes and privacy policy match the APK-only distribution model.
