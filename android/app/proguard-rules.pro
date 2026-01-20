# Keep media_kit and native video libraries
-keep class com.alexmercerind.** { *; }
-keep class io.github.alexmercerind.** { *; }

# Keep FFmpeg and libmpv native methods
-keep class **JNI { *; }
-keepclassmembers class * {
    native <methods>;
}

# Keep video codec support
-keep class android.media.** { *; }
-keep class android.hardware.** { *; }

# Keep media_kit classes
-keep class io.flutter.plugins.** { *; }

# Prevent stripping of video codecs
-dontwarn android.media.**
-dontwarn android.hardware.**
