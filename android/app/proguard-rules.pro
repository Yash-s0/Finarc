# Start with the default optimized Android rules plus Flutter's consumer rules.
# Components declared in AndroidManifest.xml (MainActivity, receivers, the
# notification listener service) are kept automatically by AGP.

# Flutter's embedding references Play Core (deferred components) which Finarc
# does not ship; silence the missing-class warnings instead of failing R8.
-dontwarn com.google.android.play.core.**

# Keep stack traces readable in Play Console crash reports.
-keepattributes SourceFile,LineNumberTable
-renamesourcefileattribute SourceFile
