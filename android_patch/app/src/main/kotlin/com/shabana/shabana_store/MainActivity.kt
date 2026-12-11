package com.shabana.shabana_store

import android.Manifest
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {

    companion object {
        @Volatile var visible = false
        @Volatile private var channel: MethodChannel? = null
        private val main = Handler(Looper.getMainLooper())

        fun send(method: String, args: Any?) {
            main.post { channel?.invokeMethod(method, args) }
        }
    }

    private val io = Executors.newCachedThreadPool()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        UpdateWorker.schedule(this)
        // أول ما المتجر يتفتح: لو بقاله أكتر من 20 دقيقة مشيّكش، يشيّك ويحدّث في الخلفية
        if (Store.isAuto(this) && System.currentTimeMillis() - Store.lastChecked(this) > 20 * 60 * 1000L) {
            UpdateWorker.checkNow(this, manual = false)
        }
        if (Build.VERSION.SDK_INT >= 33 && savedInstanceState == null) {
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1)
        }
    }

    override fun onResume() {
        super.onResume()
        visible = true
        send("resume", null)
    }

    override fun onPause() {
        visible = false
        super.onPause()
    }

    private fun bg(result: MethodChannel.Result, block: () -> Any?) {
        io.execute {
            try {
                val v = block()
                main.post { result.success(v) }
            } catch (e: Exception) {
                main.post { result.error("err", e.message ?: e.javaClass.simpleName, null) }
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "shabana_store")
        channel = ch
        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                "getApps" -> bg(result) {
                    val arr = JSONArray()
                    val apps = Store.load(this, call.argument<Boolean>("refresh") ?: true)
                    apps.forEach {
                        arr.put(it.toJson().put("busy", Installer.isBusy(it.pkg)))
                    }
                    org.json.JSONObject()
                        .put("apps", arr)
                        .put("categories", Store.categories(this))
                        .put("error", Store.lastError ?: org.json.JSONObject.NULL)
                        .put("checkedAt", Store.lastChecked(this))
                        .toString()
                }
                "cancel" -> bg(result) {
                    Installer.cancel(this, call.argument<String>("package")!!)
                    true
                }
                "getDownloads" -> bg(result) { Events.snapshot(this) }
                "clearDownloads" -> {
                    Events.clear(this)
                    result.success(true)
                }
                "battery" -> {
                    val pm = getSystemService(android.os.PowerManager::class.java)
                    result.success(
                        mapOf(
                            "exempt" to (Build.VERSION.SDK_INT < 23 || pm.isIgnoringBatteryOptimizations(packageName)),
                            "brand" to Build.MANUFACTURER.lowercase(),
                        )
                    )
                }
                "requestBattery" -> {
                    try {
                        @Suppress("BatteryLife")
                        startActivity(
                            Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:$packageName"))
                        )
                    } catch (_: Exception) {
                        try { startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)) } catch (_: Exception) {}
                    }
                    result.success(true)
                }
                "appSettings" -> {
                    // Xiaomi/Huawei: من هنا "التشغيل التلقائي" و"توفير البطارية"
                    try {
                        startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
                    } catch (_: Exception) {}
                    result.success(true)
                }
                "logError" -> {
                    val arr = try { JSONArray(Store.prefs(this).getString("errors", "[]")) } catch (_: Exception) { JSONArray() }
                    val out = JSONArray().put(
                        org.json.JSONObject().put("t", System.currentTimeMillis()).put("e", call.argument<String>("error") ?: "")
                    )
                    for (i in 0 until minOf(arr.length(), 19)) out.put(arr.get(i))
                    Store.prefs(this).edit().putString("errors", out.toString()).apply()
                    Events.log("dart error: ${call.argument<String>("error")?.take(300)}")
                    result.success(true)
                }
                "history" -> bg(result) {
                    Store.history(this, call.argument<String>("id")!!, call.argument<String>("name") ?: "")
                }
                "install" -> {
                    // التنزيل في خدمة مقدمة (WorkManager) علشان مايتقطعش لو التطبيق اتقفل
                    val id = call.argument<String>("id")!!
                    bg(result) {
                        val app = Store.load(this, refresh = false).first { it.id == id }
                        // لو موجود في الطابور أو بينزّل: مانضيفوش تاني
                        if (Installer.isBusy(app.pkg) || InstallWorker.pending(this, id)) false
                        else {
                            Events.queued(this, app)
                            InstallWorker.start(this, id)
                            true
                        }
                    }
                }
                "open" -> {
                    val pkg = call.argument<String>("package")!!
                    val launch = packageManager.getLaunchIntentForPackage(pkg)
                        ?: packageManager.getLeanbackLaunchIntentForPackage(pkg)
                    if (launch != null) startActivity(launch)
                    result.success(launch != null)
                }
                "uninstall" -> {
                    val pkg = call.argument<String>("package")!!
                    @Suppress("DEPRECATION")
                    startActivity(Intent(Intent.ACTION_UNINSTALL_PACKAGE, Uri.parse("package:$pkg")))
                    result.success(true)
                }
                "canInstall" -> result.success(Installer.canInstall(this))
                "openInstallSettings" -> {
                    if (Build.VERSION.SDK_INT >= 26) {
                        try {
                            startActivity(
                                Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName"))
                            )
                        } catch (_: Exception) {
                            startActivity(Intent(Settings.ACTION_SECURITY_SETTINGS))
                        }
                    }
                    result.success(true)
                }
                "getSettings" -> result.success(Store.settings(this))
                "setSetting" -> {
                    val key = call.argument<String>("key")!!
                    Store.setSetting(this, key, call.argument<Any>("value"))
                    if (key == "wifiOnly" || key == "interval") UpdateWorker.schedule(this, replace = true)
                    if (key == "lang") Installer.channels(this)
                    result.success(true)
                }
                "checkNow" -> {
                    UpdateWorker.checkNow(this)
                    result.success(true)
                }
                "log" -> result.success(Store.log(this))
                "info" -> {
                    val self = Store.installedVersion(this, packageName)
                    result.success(
                        mapOf(
                            "sdk" to Build.VERSION.SDK_INT,
                            "release" to Build.VERSION.RELEASE,
                            "silent" to (Build.VERSION.SDK_INT >= 31),
                            "lastChecked" to Store.lastChecked(this),
                            "version" to (self?.second ?: ""),
                            "build" to (self?.first ?: 0L),
                            "device" to "${Build.MANUFACTURER} ${Build.MODEL}",
                            "tv" to packageManager.hasSystemFeature("android.software.leanback"),
                        )
                    )
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        channel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
