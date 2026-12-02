# Keep ML Kit whole so MlKitInitProvider reflection works in release builds.
-dontwarn com.google.mlkit.**
-keep class com.google.mlkit.** { *; }
-keep interface com.google.mlkit.** { *; }

# Optional non-Latin ML Kit script recognizers referenced by the plugin.
-dontwarn com.google.android.gms.internal.mlkit_vision_text_bundled_common.**
-dontwarn com.google.android.gms.internal.mlkit_vision_text_chinese.**
-dontwarn com.google.android.gms.internal.mlkit_vision_text_devanagari.**
-dontwarn com.google.android.gms.internal.mlkit_vision_text_japanese.**
-dontwarn com.google.android.gms.internal.mlkit_vision_text_korean.**
