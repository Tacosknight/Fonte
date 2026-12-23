# Règles ProGuard / R8 pour Fonte (100 % local : Drift SQLite + Notifications locales)
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-keep class androidx.work.** { *; }
-dontwarn java.lang.invoke.StringConcatFactory
