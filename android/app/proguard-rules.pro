# flutter_local_notifications — R8 strips these in release without this
-keep class com.dexterous.** { *; }

# Gson — used internally by flutter_local_notifications
-keep class com.google.gson.** { *; }
-keepattributes Signature
-keepattributes *Annotation*