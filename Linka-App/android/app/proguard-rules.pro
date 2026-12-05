# =====================================================
# Linka App ProGuard / R8 Keep Rules
# =====================================================

# --- Suppress R8 warnings for missing compile-time only classes ---
# These are annotation processors & compile-time helpers that are NOT needed at runtime.

-dontwarn com.google.auto.value.AutoValue
-dontwarn com.google.auto.value.AutoValue$CopyAnnotations
-dontwarn com.google.auto.value.AutoValue$Builder

# OpenTelemetry (used by some SDKs for observability, not needed at runtime)
-dontwarn io.opentelemetry.**

# --- OneSignal (push notifications) ---
-keep class com.onesignal.** { *; }
-keepclassmembers class com.onesignal.** { *; }
-dontwarn com.onesignal.**

# --- Supabase / Realtime / Ktor ---
-keep class io.github.jan.supabase.** { *; }
-keep class io.ktor.** { *; }
-dontwarn io.ktor.**
-dontwarn io.github.jan.supabase.**

# --- Keep serializable models ---
-keepattributes *Annotation*
-keepattributes Signature
-keepattributes EnclosingMethod
-keepattributes InnerClasses

# --- Keep Flutter engine classes ---
-keep class io.flutter.** { *; }
-dontwarn io.flutter.**

# --- Kotlin ---
-dontwarn kotlin.**
-keep class kotlin.** { *; }
-keepclassmembers class **$WhenMappings { *; }

# --- OkHttp (used by many network libraries) ---
-dontwarn okhttp3.**
-dontwarn okio.**
-keep class okhttp3.** { *; }

# --- Gson (used for JSON serialization) ---
-keep class com.google.gson.** { *; }

# --- Suppress R8 warnings for AndroidX Window (foldables/sidecars) ---
-dontwarn androidx.window.extensions.**
-keep class androidx.window.extensions.** { *; }
-dontwarn androidx.window.sidecar.**
-keep class androidx.window.sidecar.** { *; }

# --- Flutter Callkit Incoming ---
-keep class com.hiennv.flutter_callkit_incoming.** { *; }

# --- Flutter WebRTC ---
-keep class org.webrtc.** { *; }
