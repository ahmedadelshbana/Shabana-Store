package com.shabana.shabana_store

import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL

/**
 * الكتالوج: apps.json (الأسماء والأيقونات) + GitHub Releases (آخر نسخة من كل تطبيق).
 * شكل الـ release: tag = "<id>-<versionCode>"، والملف = "<id>.apk"، والاسم = "<الاسم> <versionName>".
 */
object Store {
    const val REPO = "ahmedadelshbana/shabana-store"
    private const val CATALOG = "https://raw.githubusercontent.com/$REPO/main/apps.json"
    private const val RELEASES = "https://api.github.com/repos/$REPO/releases?per_page=100"
    private const val PREFS = "store"

    data class App(
        val id: String,
        val pkg: String,
        val name: String,
        val description: String,
        val icon: String,
        val versionCode: Long,
        val versionName: String,
        val apkUrl: String?,
        val size: Long,
        val notes: String,
        val installedCode: Long,
        val installedName: String?,
        val managed: Boolean,
    ) {
        val hasUpdate get() = installedCode > 0 && apkUrl != null && versionCode > installedCode

        fun toJson(): JSONObject = JSONObject()
            .put("id", id).put("package", pkg).put("name", name)
            .put("description", description).put("icon", icon)
            .put("versionCode", versionCode).put("versionName", versionName)
            .put("apkUrl", apkUrl ?: JSONObject.NULL).put("size", size).put("notes", notes)
            .put("installedCode", installedCode)
            .put("installedName", installedName ?: JSONObject.NULL)
            .put("managed", managed).put("hasUpdate", hasUpdate)
    }

    fun prefs(ctx: Context) = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun isAuto(ctx: Context) = prefs(ctx).getBoolean("auto", true)
    fun setAuto(ctx: Context, v: Boolean) = prefs(ctx).edit().putBoolean("auto", v).apply()

    private fun http(url: String): String {
        val c = URL(url).openConnection() as HttpURLConnection
        c.connectTimeout = 15000
        c.readTimeout = 20000
        c.setRequestProperty("User-Agent", "ShabanaStore")
        c.setRequestProperty("Accept", "application/vnd.github+json")
        c.setRequestProperty("Cache-Control", "no-cache")
        try {
            if (c.responseCode !in 200..299) throw Exception("HTTP ${c.responseCode}")
            return c.inputStream.bufferedReader().use { it.readText() }
        } finally {
            c.disconnect()
        }
    }

    /** بيجيب من النت، ولو فشل (مفيش نت أو GitHub عامل limit) بيرجع لآخر نسخة محفوظة. */
    @Synchronized
    fun load(ctx: Context, refresh: Boolean = true): List<App> {
        val p = prefs(ctx)
        var catalog = p.getString("catalog", null)
        var releases = p.getString("releases", null)
        if (refresh || catalog == null || releases == null) {
            try {
                val c = http(CATALOG + "?t=" + System.currentTimeMillis())
                val r = http(RELEASES)
                catalog = c
                releases = r
                p.edit().putString("catalog", c).putString("releases", r)
                    .putLong("checkedAt", System.currentTimeMillis()).apply()
            } catch (e: Exception) {
                if (catalog == null || releases == null) throw e
            }
        }
        return merge(ctx, JSONObject(catalog!!).getJSONArray("apps"), JSONArray(releases!!))
    }

    fun lastChecked(ctx: Context) = prefs(ctx).getLong("checkedAt", 0)

    private fun merge(ctx: Context, apps: JSONArray, releases: JSONArray): List<App> {
        // آخر release لكل تطبيق
        val latest = HashMap<String, JSONObject>()
        val latestCode = HashMap<String, Long>()
        for (i in 0 until releases.length()) {
            val r = releases.getJSONObject(i)
            if (r.optBoolean("draft") || r.optBoolean("prerelease")) continue
            val tag = r.optString("tag_name")
            val dash = tag.lastIndexOf('-')
            if (dash <= 0) continue
            val id = tag.substring(0, dash)
            val code = tag.substring(dash + 1).toLongOrNull() ?: continue
            if (code > (latestCode[id] ?: -1)) {
                latestCode[id] = code
                latest[id] = r
            }
        }
        val out = ArrayList<App>()
        for (i in 0 until apps.length()) {
            val a = apps.getJSONObject(i)
            val id = a.getString("id")
            val pkg = a.getString("package")
            val rel = latest[id]
            var apk: String? = null
            var size = 0L
            if (rel != null) {
                val assets = rel.optJSONArray("assets") ?: JSONArray()
                for (j in 0 until assets.length()) {
                    val asset = assets.getJSONObject(j)
                    if (asset.optString("name").endsWith(".apk")) {
                        apk = asset.optString("browser_download_url")
                        size = asset.optLong("size")
                        break
                    }
                }
            }
            val name = a.optString("name", id)
            val versionName = rel?.optString("name")?.removePrefix(name)?.trim().orEmpty()
            val installed = installedVersion(ctx, pkg)
            out.add(
                App(
                    id = id, pkg = pkg, name = name,
                    description = a.optString("description"),
                    icon = a.optString("icon"),
                    versionCode = latestCode[id] ?: 0,
                    versionName = versionName,
                    apkUrl = apk, size = size,
                    notes = rel?.optString("body").orEmpty(),
                    installedCode = installed?.first ?: 0,
                    installedName = installed?.second,
                    managed = installed != null && installerOf(ctx, pkg) == ctx.packageName,
                )
            )
        }
        return out
    }

    @Suppress("DEPRECATION")
    fun installedVersion(ctx: Context, pkg: String): Pair<Long, String>? = try {
        val info = ctx.packageManager.getPackageInfo(pkg, 0)
        val code = if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()
        code to (info.versionName ?: "")
    } catch (e: PackageManager.NameNotFoundException) {
        null
    }

    @Suppress("DEPRECATION")
    fun installerOf(ctx: Context, pkg: String): String? = try {
        if (Build.VERSION.SDK_INT >= 30) ctx.packageManager.getInstallSourceInfo(pkg).installingPackageName
        else ctx.packageManager.getInstallerPackageName(pkg)
    } catch (e: Exception) {
        null
    }
}
