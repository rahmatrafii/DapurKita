package com.example.dapurkita

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import org.json.JSONArray

class CookingReminder : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (!enabled(context)) return
        val plans = JSONArray(read(context))
        if (intent.action == Intent.ACTION_BOOT_COMPLETED) {
            for (index in 0 until plans.length()) {
                val plan = plans.getJSONObject(index)
                if (plan.getBoolean("remind")) {
                    schedule(context, plan.getString("id"), plan.getLong("when"))
                }
            }
            return
        }
        val id = intent.data?.lastPathSegment ?: return
        val time = intent.getLongExtra("when", -1)
        for (index in 0 until plans.length()) {
            val plan = plans.getJSONObject(index)
            if (plan.getString("id") == id && plan.getBoolean("remind") &&
                plan.getLong("when") == time
            ) {
                val recipe = if (plan.optBoolean("nameInIndonesian")) plan.getString("name")
                    else "Buka Rencana Masak untuk melihat resep."
                show(context, id, recipe)
                return
            }
        }
    }

    companion object {
        private const val CHANNEL = "cooking-plans"

        fun storage(context: Context) =
            context.getSharedPreferences("dapurkita-cooking-plans", Context.MODE_PRIVATE)

        fun read(context: Context) = storage(context).getString("plans", "[]") ?: "[]"

        fun createChannel(context: Context) {
            if (Build.VERSION.SDK_INT >= 26) {
                context.getSystemService(NotificationManager::class.java).createNotificationChannel(
                    NotificationChannel(CHANNEL, "Rencana Masak", NotificationManager.IMPORTANCE_DEFAULT)
                )
            }
        }

        fun enabled(context: Context): Boolean {
            if (Build.VERSION.SDK_INT >= 33 &&
                context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
            ) return false
            val manager = context.getSystemService(NotificationManager::class.java)
            return manager.areNotificationsEnabled() && (Build.VERSION.SDK_INT < 26 ||
                manager.getNotificationChannel(CHANNEL)?.importance != NotificationManager.IMPORTANCE_NONE)
        }

        private fun alarmIntent(context: Context, id: String) =
            Intent(context, CookingReminder::class.java).setData(Uri.parse("dapurkita://plan/$id"))

        fun schedule(context: Context, id: String, time: Long): Boolean {
            if (!enabled(context) || time <= System.currentTimeMillis()) return false
            val alarms = context.getSystemService(AlarmManager::class.java)
            val pending = PendingIntent.getBroadcast(
                context, 0, alarmIntent(context, id).putExtra("when", time),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
            )
            if (Build.VERSION.SDK_INT < 31) {
                alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, time, pending)
            } else {
                alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, time, pending)
            }
            return true
        }

        fun cancel(context: Context, id: String) {
            val pending = PendingIntent.getBroadcast(
                context, 0, alarmIntent(context, id),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_NO_CREATE
            ) ?: return
            context.getSystemService(AlarmManager::class.java).cancel(pending)
            pending.cancel()
        }

        private fun show(context: Context, id: String, recipe: String) {
            createChannel(context)
            val open = PendingIntent.getActivity(
                context, 0, Intent(context, MainActivity::class.java),
                PendingIntent.FLAG_IMMUTABLE
            )
            val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL)
                else Notification.Builder(context)
            val notice = builder.setSmallIcon(android.R.drawable.ic_dialog_info)
                .setContentTitle("Waktunya memasak")
                .setContentText(recipe)
                .setContentIntent(open)
                .setAutoCancel(true)
                .build()
            context.getSystemService(NotificationManager::class.java).notify(id, 1, notice)
        }
    }
}
