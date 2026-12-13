package com.example.dapurkita

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var permissionResult: MethodChannel.Result? = null
    private var recipeTranslator: RecipeTranslator? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        recipeTranslator = RecipeTranslator(flutterEngine.dartExecutor.binaryMessenger)
        val favorites = getSharedPreferences("dapurkita-favorites", MODE_PRIVATE)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dapurkita/favorites")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "load" -> result.success(favorites.getString("recipes", null))
                    "write" -> {
                        val saved = favorites.edit()
                            .putString("recipes", call.arguments as String).commit()
                        if (saved) result.success(null)
                        else result.error("storage", "Favorit gagal disimpan.", null)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dapurkita/reminders")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "load" -> result.success(CookingReminder.read(this))
                        "write" -> {
                            val saved = CookingReminder.storage(this).edit()
                                .putString("plans", call.arguments as String).commit()
                            if (saved) result.success(null)
                            else result.error("storage", "Jadwal gagal disimpan.", null)
                        }
                        "enabled" -> result.success(CookingReminder.enabled(this))
                        "allowed" -> {
                            CookingReminder.createChannel(this)
                            if (Build.VERSION.SDK_INT >= 33 &&
                                checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                            ) {
                                if (permissionResult != null) {
                                    result.success(false)
                                } else {
                                    permissionResult = result
                                    requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 21)
                                }
                            } else {
                                result.success(CookingReminder.enabled(this))
                            }
                        }
                        "schedule" -> result.success(CookingReminder.schedule(
                            this, requireNotNull(call.argument<String>("id")),
                            requireNotNull(call.argument<Number>("when")).toLong()
                        ))
                        "cancel" -> {
                            CookingReminder.cancel(this, call.arguments as String)
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (error: Exception) {
                    result.error("cooking_plan", error.message, null)
                }
            }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        recipeTranslator?.close()
        recipeTranslator = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 21) {
            permissionResult?.success(CookingReminder.enabled(this))
            permissionResult = null
        }
    }
}
