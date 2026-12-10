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
        private var channel: MethodChannel? = null
        private val main = Handler(Looper.getMainLooper())

        fun send(method: String, args: Any?) {
            main.post { channel?.invokeMethod(method, args) }
        }
    }

    private val io = Executors.newFixedThreadPool(2)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        UpdateWorker.schedule(this)
        if (Build.VERSION.SDK_INT >= 33) {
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

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "shabana_store")
        channel = ch
        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                "getApps" -> {
                    val refresh = call.argument<Boolean>("refresh") ?: true
                    io.execute {
                        try {
                            val arr = JSONArray()
                            Store.load(this, refresh).forEach { arr.put(it.toJson()) }
                            main.post { result.success(arr.toString()) }
                        } catch (e: Exception) {
                            main.post { result.error("net", e.message, null) }
                        }
                    }
                }
                "install" -> {
                    val id = call.argument<String>("id")
                    io.execute {
                        try {
                            val app = Store.load(this, refresh = false).first { it.id == id }
                            val file = Installer.download(this, app) { pct ->
                                send("progress", mapOf("package" to app.pkg, "progress" to pct))
                            }
                            send("status", mapOf("package" to app.pkg, "status" to "installing"))
                            Installer.install(this, file, app)
                            main.post { result.success(true) }
                        } catch (e: Exception) {
                            main.post { result.error("install", e.message, null) }
                        }
                    }
                }
                "open" -> {
                    val pkg = call.argument<String>("package")!!
                    val pm = packageManager
                    val launch = pm.getLaunchIntentForPackage(pkg) ?: pm.getLeanbackLaunchIntentForPackage(pkg)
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
                "getAuto" -> result.success(Store.isAuto(this))
                "setAuto" -> {
                    Store.setAuto(this, call.argument<Boolean>("value") ?: true)
                    result.success(true)
                }
                "info" -> result.success(
                    mapOf(
                        "sdk" to Build.VERSION.SDK_INT,
                        "silent" to (Build.VERSION.SDK_INT >= 31),
                        "lastChecked" to Store.lastChecked(this),
                    )
                )
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        if (channel != null && isFinishing) channel = null
        super.onDestroy()
    }
}
