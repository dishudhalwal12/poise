# Poise release keep rules.
# Tauri's Android runtime and our Kotlin plugin are reflection-driven:
# PluginManager reflectively instantiates @TauriPlugin classes and
# invokes @Command / @ActivityCallback / @PermissionCallback methods,
# and Jackson databind maps @InvokeArg classes by field access.
# Stripping or obfuscating any of those breaks the JS->Kotlin bridge
# at runtime, so keep them fully.

-dontwarn app.tauri.**
-dontwarn com.fasterxml.jackson.**
-dontwarn org.json.**

# Tauri runtime + generated activity/webview glue
-keep class app.tauri.** { *; }
-keep class com.poise.app.** { *; }

# Poise custom Kotlin plugin: plugin class, command/arg classes,
# SQLite helper, image utils, diagnostics holder.
-keep class app.tauri.poise.** { *; }

# Foreground service is instantiated by the framework from the manifest.
-keep public class app.tauri.poise.OverlayService extends android.app.Service {
    public <init>(...);
}

# Reflection entry points (belt-and-braces for any plugin class,
# including future ones outside app.tauri.*).
-keepclassmembers class * {
    @app.tauri.annotation.Command <methods>;
    @app.tauri.annotation.ActivityCallback <methods>;
    @app.tauri.annotation.PermissionCallback <methods>;
}
-keep @app.tauri.annotation.TauriPlugin class * { *; }
-keep @app.tauri.annotation.InvokeArg class * { *; }

# JNI entry points (Tauri Rust <-> Kotlin bridge)
-keepclasseswithmembernames class * {
    native <methods>;
}

# WebView JS interfaces injected by the Tauri runtime
-keepclassmembers class * {
    @android.webkit.JavascriptInterface <methods>;
}

# Jackson databind (ObjectMapper reflection + ServiceLoader modules)
-keep class com.fasterxml.jackson.databind.** { *; }
-keep class com.fasterxml.jackson.core.** { *; }
-keepclassmembers class * implements com.fasterxml.jackson.databind.Module {
    public <init>(...);
}

# Enum valueOf/valueOf safety for R8
-keepclassmembers enum * {
    public static **[] values();
    public static ** valueOf(java.lang.String);
}

# Keep useful crash diagnostics without leaking source names
-keepattributes SourceFile,LineNumberTable
-keepattributes RuntimeVisibleAnnotations,RuntimeInvisibleAnnotations,AnnotationDefault,InnerClasses,EnclosingMethod
-renamesourcefileattribute SourceFile

# ML Kit pose detection (merged test branch) pulls in WorkManager/Room,
# whose generated database implementations are loaded reflectively by
# androidx.startup at process start. Without these keeps the release
# build crashes on launch with:
#   Failed to create an instance of androidx.work.impl.WorkDatabase
-keep class androidx.work.** { *; }
-keep class androidx.room.** { *; }
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.mlkit.**
-dontwarn androidx.work.**
-dontwarn androidx.room.**
