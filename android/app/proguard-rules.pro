
-keep class com.follow.clash.models.** { *; }

-keep class com.follow.clash.service.models.** { *; }

# Flutter plugin pigeon/registrar classes are reached only via reflection from
# the Dart message dispatcher; without keeps, R8 strips their methods and the
# matching Dart messenger calls fail with NoSuchMethodError at runtime
# (observed with shared_preferences_android: prefs unreadable => "cache
# corrupted" boot loop). Plugin AARs ship no consumer rules of their own.
-keep class io.flutter.plugins.** { *; }

# The Flutter engine's pigeon dispatcher (shipped un-minified inside
# flutter_embedding) resolves host methods reflectively by exact parameter
# types, including kotlin.coroutines.Continuation for suspend methods.
# Keeping only the plugin class renames that parameter type (R8 -> e.g.
# "o.Continuation"), so the lookup misses and throws NoSuchMethodError again.
# Pin kotlin.coroutines so signatures match the engine's expectation.
-keep class kotlin.coroutines.** { *; }
-keepattributes Signature, InnerClasses, EnclosingMethod, *Annotation*
