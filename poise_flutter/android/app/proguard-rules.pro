
# ML Kit pose detection pulls in WorkManager/Room, whose generated
# database impls load reflectively via androidx.startup at process
# start. Without these keeps the release build crashes on launch:
#   Failed to create an instance of androidx.work.impl.WorkDatabase
-keep class androidx.work.** { *; }
-keep class androidx.room.** { *; }
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.mlkit.**
-dontwarn androidx.work.**
-dontwarn androidx.room.**
