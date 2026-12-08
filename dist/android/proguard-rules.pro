# R8 rules for the Godot Gradle build (dist/android/enable_r8.sh copies this
# file into android/build). Godot's native code calls its Java side through
# JNI by class and method name, and loads plugins by reflection, so all of
# Godot stays as it is; R8 still drops and optimizes the unused library code
# (AndroidX, Kotlin) around it.
-keep class org.godotengine.** { *; }
-keep interface org.godotengine.** { *; }
-keep class com.godot.game.** { *; }
-keepclasseswithmembernames,includedescriptorclasses class * {
    native <methods>;
}
# No renaming: crash reports in the Play Console stay readable without a
# mapping file to upload.
-dontobfuscate
-dontwarn org.godotengine.**
