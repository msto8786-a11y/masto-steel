# Keep Mobile Scanner plugin & MethodChannel bindings
-keep class dev.steenbakker.mobile_scanner.** { *; }

# Keep Google ML Kit Barcode Scanning & Barhopper native JNI bindings
-keep class com.google.mlkit.** { *; }
-keep interface com.google.mlkit.** { *; }
-keep class com.google.android.libraries.barhopper.** { *; }
-keep class com.google.photos.** { *; }
-keep class com.google.android.gms.** { *; }

# Keep AndroidX CameraX classes used reflectively by Camera2/Lifecycle
-keep class androidx.camera.** { *; }
-keep interface androidx.camera.** { *; }
-keepclassmembers class * extends androidx.camera.core.UseCase { *; }

# Keep enums used by native/reflection APIs
-keepclassmembers class * extends java.lang.Enum {
    <fields>;
    public static **[] values();
    public static ** valueOf(java.lang.String);
}
