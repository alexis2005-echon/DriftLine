# DriftlinePush Android plugin

Gets the Firebase Cloud Messaging device token for the game.

Rebuild after changing the Java code (JDK 17, Android SDK 36):

    gradle -p android_plugin/driftline_push assembleRelease
    cp android_plugin/driftline_push/build/outputs/aar/driftline-push-release.aar addons/driftline_push/driftline-push.aar

To export with push notifications, put the Firebase `google-services.json` in `android/` (gitignored, never commit it).
