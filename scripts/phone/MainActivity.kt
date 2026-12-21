package com.damarcr.damarccrr

import android.Manifest
import android.app.*
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.*
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import android.text.format.DateFormat
import android.widget.RemoteViews
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Date

private const val cacheName = "damar_phone"
private val channels = mapOf("community" to "المجتمع", "wallet" to "المحفظة", "awards" to "الأوسمة")
private fun launch(c: Context): PendingIntent {
    val i = Intent(c, MainActivity::class.java)
        .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
    return PendingIntent.getActivity(c, 0, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
}

class DamarWidget : AppWidgetProvider() {
    override fun onUpdate(c: Context, manager: AppWidgetManager, ids: IntArray) {
        val prefs = c.getSharedPreferences(cacheName, Context.MODE_PRIVATE)
        val at = prefs.getLong("at", 0L)
        val count = prefs.getInt("count", 0)
        val views = RemoteViews(c.packageName, R.layout.damar_widget)
        views.setTextViewText(R.id.damar_count, if (at == 0L) "افتح التطبيق" else "آخر حضور  •  $count")
        val stamp = if (at == 0L) "بانتظار المزامنة" else DateFormat.format("yyyy/MM/dd  HH:mm", Date(at))
        views.setTextViewText(R.id.damar_stamp, stamp)
        views.setOnClickPendingIntent(R.id.damar_tap, launch(c))
        manager.updateAppWidget(ids, views)
    }
}

class MainActivity : FlutterActivity() {
    private val prefs by lazy { getSharedPreferences(cacheName, Context.MODE_PRIVATE) }
    private val notifications by lazy { getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager }

    private fun refresh() {
        val m = AppWidgetManager.getInstance(this)
        DamarWidget().onUpdate(this, m, m.getAppWidgetIds(ComponentName(this, DamarWidget::class.java)))
    }
    private fun enabled(): Boolean =
        prefs.getBoolean("alerts", false) &&
        (Build.VERSION.SDK_INT < 24 || notifications.areNotificationsEnabled()) &&
        (Build.VERSION.SDK_INT < 33 || checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED)

    @Suppress("DEPRECATION")
    private fun show(channel: String, title: String, label: String): Boolean {
        if (!enabled() || !channels.containsKey(channel)) return false
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, channel) else Notification.Builder(this)
        notifications.notify(title.hashCode(), b.setSmallIcon(R.drawable.damar_notice)
            .setContentTitle(title).setContentText(label).setAutoCancel(true)
            .setVisibility(Notification.VISIBILITY_PRIVATE).setContentIntent(launch(this)).build())
        return true
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.damarcr.damarccrr/phone")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "localDirectory" -> result.success(noBackupFilesDir.absolutePath)
                        "pulse", "reset" -> {
                            prefs.edit().putLong("at", call.argument<Number>("at")?.toLong() ?: 0L)
                                .putInt("count", call.argument<Int>("online") ?: 0).apply()
                            refresh()
                            result.success(true)
                        }
                        "state" -> result.success(enabled())
                        "switch" -> {
                            val yes = call.argument<Boolean>("yes") == true
                            prefs.edit().putBoolean("alerts", yes).apply()
                            if (yes && Build.VERSION.SDK_INT >= 26) {
                                channels.forEach { (id, name) ->
                                    notifications.createNotificationChannel(NotificationChannel(id, name, NotificationManager.IMPORTANCE_DEFAULT))
                                }
                            }
                            if (yes && Build.VERSION.SDK_INT >= 33 && !enabled()) {
                                requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 630)
                            }
                            result.success(enabled())
                        }
                        "settings" -> {
                            val intent = if (Build.VERSION.SDK_INT >= 26) {
                                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                            } else Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, android.net.Uri.parse("package:$packageName"))
                            startActivity(intent)
                            result.success(true)
                        }
                        "notify" -> result.success(show(call.argument<String>("channel") ?: "",
                            call.argument<String>("title") ?: "DAMAR", call.argument<String>("label") ?: ""))
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("ANDROID_PHONE", e.javaClass.simpleName, null)
                }
            }
    }
}
