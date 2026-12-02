# ===== 每日一说 · release 混淆保留规则 =====
# 背景：ML Kit / WorkManager 传递依赖 Room，数据库实现类由反射按无参构造创建，
# R8 收缩时会误删该构造，导致启动时崩溃：
# Failed to create an instance of androidx.work.impl.WorkDatabase

# WorkManager 全部类保留
-keep class androidx.work.** { *; }
-keep interface androidx.work.** { *; }

# Room 数据库及其生成实现（反射实例化）
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep @androidx.room.Database class * { *; }
-keep class **_Impl { *; }
-keep class androidx.room.** { *; }

# ML Kit 组件注册器（反射无参构造）
-keep class com.google.mlkit.** { *; }
-keep interface com.google.mlkit.** { *; }

# 保留注解
-keepattributes *Annotation*
-keepattributes Signature
-keepattributes InnerClasses
