# flutter_local_notifications serialises notification details with Gson;
# R8 must not rename those classes.
-keep class com.dexterous.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
