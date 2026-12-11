package com.shabana.shabana_store

import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL

/**
 * الكتالوج: apps.json (الأسماء والأيقونات) + GitHub Releases (النسخ).
 * شكل الـ release: tag = "<id>-<versionCode>"، والملف = "<id>.apk"، والاسم = "<الاسم> <versionName>".
 */
object Store {
    const val REPO = "ahmedadelshbana/Shabana-Store"
    private const val CATALOG = "https://raw.githubusercontent.com/$REPO/main/apps.json"
    private const val RELEASES = "https://api.github.com/repos/$REPO/releases?per_page=100"
    /** فهرس كل الإصدارات (بيتعمل تلقائي في GitHub Actions). التنزيل منه مالوش حد طلبات زي الـ API */
    private const val INDEX = "https://github.com/$REPO/releases/download/index/index.json"

    /** آخر خطأ في الاتصال (null = آخر تحديث نجح) */
    @Volatile var lastError: String? = null

    data class App(
        val id: String,
        val pkg: String,
        val name: String,
        val description: String,
        val descriptionEn: String,
        val icon: String,
        val color: String,
        val versionCode: Long,
        val versionName: String,
        val apkUrl: String?,
        val size: Long,
        val notes: String,
        val date: String,
        val category: String,
        val tagline: String,
        val taglineEn: String,
        val platforms: List<String>,
        val sha256: String,
        val downloads: Long,
        val installedCode: Long,
        val installedName: String?,
        val managed: Boolean,
    ) {
        val hasUpdate get() = installedCode > 0 && apkUrl != null && versionCode > installedCode

        fun toJson(): JSONObject = JSONObject()
            .put("id", id).put("package", pkg).put("name", name)
            .put("description", description).put("descriptionEn", descriptionEn)
            .put("icon", icon).put("color", color)
            .put("versionCode", versionCode).put("versionName", versionName)
            .put("apkUrl", apkUrl ?: JSONObject.NULL).put("size", size)
            .put("notes", notes).put("date", date)
            .put("category", category).put("tagline", tagline).put("taglineEn", taglineEn)
            .put("platforms", JSONArray(platforms))
            .put("downloads", downloads)
            .put("installedCode", installedCode)
            .put("installedName", installedName ?: JSONObject.NULL)
            .put("managed", managed).put("hasUpdate", hasUpdate)
    }

    fun prefs(ctx: Context) = ctx.getSharedPreferences("store", Context.MODE_PRIVATE)

    // ---------- الإعدادات ----------
    fun isAuto(ctx: Context) = prefs(ctx).getBoolean("auto", true)
    fun wifiOnly(ctx: Context) = prefs(ctx).getBoolean("wifiOnly", false)
    fun interval(ctx: Context) = prefs(ctx).getInt("interval", 1)
    fun lang(ctx: Context) = prefs(ctx).getString("lang", "en") ?: "en"
    fun theme(ctx: Context) = prefs(ctx).getString("theme", "system") ?: "system"
    fun t(ctx: Context, ar: String, en: String) = if (lang(ctx) == "en") en else ar

    fun settings(ctx: Context): Map<String, Any> = mapOf(
        "auto" to isAuto(ctx), "wifiOnly" to wifiOnly(ctx),
        "interval" to interval(ctx), "lang" to lang(ctx), "theme" to theme(ctx),
        "motion" to (prefs(ctx).getString("motion", "system") ?: "system"),
    )

    fun setSetting(ctx: Context, key: String, value: Any?) {
        val e = prefs(ctx).edit()
        when (value) {
            is Boolean -> e.putBoolean(key, value)
            is Number -> e.putInt(key, value.toInt())
            is String -> e.putString(key, value)
        }
        e.apply()
    }

    // ---------- سجل التحديثات ----------
    fun log(ctx: Context): String = prefs(ctx).getString("log", "[]") ?: "[]"

    @Synchronized
    fun addLog(ctx: Context, name: String, version: String, auto: Boolean) {
        val old = JSONArray(log(ctx))
        val arr = JSONArray().put(
            JSONObject().put("name", name).put("version", version)
                .put("time", System.currentTimeMillis()).put("auto", auto)
        )
        for (i in 0 until minOf(old.length(), 29)) arr.put(old.get(i))
        prefs(ctx).edit().putString("log", arr.toString()).apply()
    }

    // ---------- الشبكة ----------
    @Volatile private var appCtx: Context? = null

    /**
     * طلب HTTP مع ETag: لو البيانات ماتغيرتش GitHub بيرد 304 ومابيحسبهاش من حد الـ 60 طلب/ساعة.
     */
    private fun http(url: String): String {
        val ctx = appCtx
        val key = "etag:" + url.substringBefore("?t=")
        val p = ctx?.let { prefs(it) }
        val c = URL(url).openConnection() as HttpURLConnection
        c.instanceFollowRedirects = true
        c.connectTimeout = 15000
        c.readTimeout = 20000
        c.setRequestProperty("User-Agent", "ShabanaStore")
        if (url.contains("api.github.com")) c.setRequestProperty("Accept", "application/vnd.github+json")
        val cached = p?.getString("$key:body", null)
        val etag = p?.getString(key, null)
        if (cached != null && etag != null) c.setRequestProperty("If-None-Match", etag)
        try {
            val code = c.responseCode
            if (code == 304 && cached != null) return cached
            if (code == 403 || code == 429) {
                val reset = c.getHeaderField("X-RateLimit-Reset")?.toLongOrNull()
                if (c.getHeaderField("X-RateLimit-Remaining") == "0" && reset != null) {
                    val mins = ((reset * 1000 - System.currentTimeMillis()) / 60000).coerceAtLeast(1)
                    throw Exception("GitHub limit — retry in $mins min")
                }
            }
            if (code !in 200..299) throw Exception("HTTP $code")
            val body = c.inputStream.bufferedReader().use { it.readText() }
            val newTag = c.getHeaderField("ETag")
            if (p != null && newTag != null) p.edit().putString(key, newTag).putString("$key:body", body).apply()
            return body
        } finally {
            c.disconnect()
        }
    }

    /** بيجيب من النت، ولو فشل بيرجع لآخر نسخة محفوظة. */
    @Synchronized
    fun load(ctx: Context, refresh: Boolean = true): List<App> {
        appCtx = ctx.applicationContext
        val p = prefs(ctx)
        var catalog = p.getString("catalog", null)
        var releases = p.getString("releases", null)
        if (refresh || catalog == null || releases == null) {
            try {
                val c = http(CATALOG + "?t=" + System.currentTimeMillis())
                val r = fetchReleases()
                JSONObject(c).getJSONArray("apps") // يتأكد إنه سليم قبل ما يحفظه
                JSONArray(r)
                catalog = c
                releases = r
                p.edit().putString("catalog", c).putString("releases", r)
                    .putLong("checkedAt", System.currentTimeMillis()).apply()
                lastError = null
            } catch (e: Exception) {
                lastError = e.message ?: e.javaClass.simpleName
                if (catalog == null || releases == null) throw e
            }
        }
        return merge(ctx, JSONObject(catalog!!).getJSONArray("apps"), JSONArray(releases!!))
    }

    fun lastChecked(ctx: Context) = prefs(ctx).getLong("checkedAt", 0)

    /** كل الإصدارات (أكتر من صفحة) علشان مفيش تطبيق يختفي لو إصداراته قديمة */
    private fun fetchReleases(): String {
        // الأول: الفهرس (من غير حد طلبات). لو مش موجود نرجع للـ API
        try {
            val idx = http(INDEX + "?t=" + System.currentTimeMillis())
            val arr = JSONArray(idx)
            if (arr.length() > 0) return idx
        } catch (e: Exception) {
            Events.log("index unavailable: ${e.message}")
        }
        val all = JSONArray()
        for (page in 1..5) {
            val arr = JSONArray(http("$RELEASES&page=$page"))
            for (i in 0 until arr.length()) all.put(arr.get(i))
            if (arr.length() < 100) break
        }
        return all.toString()
    }

    /** التصنيفات من apps.json */
    fun categories(ctx: Context): JSONArray =
        try { JSONObject(prefs(ctx).getString("catalog", "{}")!!).optJSONArray("categories") ?: JSONArray() }
        catch (_: Exception) { JSONArray() }

    private fun parseTag(tag: String): Pair<String, Long>? {
        val dash = tag.lastIndexOf('-')
        if (dash <= 0) return null
        val code = tag.substring(dash + 1).toLongOrNull() ?: return null
        return tag.substring(0, dash) to code
    }

    private fun apkAsset(rel: JSONObject): JSONObject? {
        val assets = rel.optJSONArray("assets") ?: return null
        for (j in 0 until assets.length()) {
            val a = assets.getJSONObject(j)
            if (a.optString("name").endsWith(".apk")) return a
        }
        return null
    }

    private fun apkOf(rel: JSONObject): Pair<String, Long>? =
        apkAsset(rel)?.let { it.optString("browser_download_url") to it.optLong("size") }

    private fun merge(ctx: Context, apps: JSONArray, releases: JSONArray): List<App> {
        val latest = HashMap<String, JSONObject>()
        val latestCode = HashMap<String, Long>()
        for (i in 0 until releases.length()) {
            val r = releases.getJSONObject(i)
            if (r.optBoolean("draft") || r.optBoolean("prerelease") || apkOf(r) == null) continue
            val parsed = parseTag(r.optString("tag_name")) ?: continue
            if (parsed.second > (latestCode[parsed.first] ?: -1)) {
                latestCode[parsed.first] = parsed.second
                latest[parsed.first] = r
            }
        }
        // عدد مرات التحميل لكل تطبيق (مجموع كل الإصدارات)
        val counts = HashMap<String, Long>()
        for (i in 0 until releases.length()) {
            val r = releases.getJSONObject(i)
            val parsed = parseTag(r.optString("tag_name")) ?: continue
            val n = apkAsset(r)?.optLong("download_count") ?: 0
            counts[parsed.first] = (counts[parsed.first] ?: 0) + n
        }
        val out = ArrayList<App>()
        for (i in 0 until apps.length()) {
            val a = apps.getJSONObject(i)
            val id = a.getString("id")
            val pkg = a.getString("package")
            val rel = latest[id]
            val apk = rel?.let { apkOf(it) }
            val name = a.optString("name", id)
            val installed = installedVersion(ctx, pkg)
            out.add(
                App(
                    id = id, pkg = pkg, name = name,
                    description = a.optString("description"),
                    descriptionEn = a.optString("description_en", a.optString("description")),
                    icon = a.optString("icon"),
                    color = a.optString("color", "#5ED6C1"),
                    versionCode = latestCode[id] ?: 0,
                    versionName = rel?.optString("name")?.removePrefix(name)?.trim().orEmpty(),
                    apkUrl = apk?.first, size = apk?.second ?: 0,
                    // GitHub بيحط sha256 لكل ملف: "sha256:abc..."
                    downloads = counts[id] ?: 0,
                    sha256 = rel?.let { apkAsset(it) }?.optString("digest").orEmpty()
                        .removePrefix("sha256:").takeIf { it.length == 64 }.orEmpty(),
                    notes = rel?.optString("body").orEmpty(),
                    date = rel?.optString("published_at").orEmpty(),
                    category = a.optString("category", "other"),
                    tagline = a.optString("tagline", a.optString("description")),
                    taglineEn = a.optString("tagline_en", a.optString("description_en", a.optString("description"))),
                    platforms = a.optJSONArray("platforms")?.let { arr -> (0 until arr.length()).map { arr.getString(it) } }
                        ?: listOf("phone", "tv"),
                    installedCode = installed?.first ?: 0,
                    installedName = installed?.second,
                    managed = installed != null &&
                        (pkg == ctx.packageName || installerOf(ctx, pkg) == ctx.packageName),
                )
            )
        }
        return out
    }

    /** كل نسخ تطبيق معيّن (لقسم "الجديد") من الكاش. */
    fun history(ctx: Context, id: String, name: String): String {
        val arr = JSONArray(prefs(ctx).getString("releases", "[]"))
        val list = ArrayList<JSONObject>()
        for (i in 0 until arr.length()) {
            val r = arr.getJSONObject(i)
            val parsed = parseTag(r.optString("tag_name")) ?: continue
            if (parsed.first != id || r.optBoolean("draft")) continue
            list.add(
                JSONObject().put("code", parsed.second)
                    .put("version", r.optString("name").removePrefix(name).trim())
                    .put("notes", r.optString("body"))
                    .put("date", r.optString("published_at"))
            )
        }
        list.sortByDescending { it.getLong("code") }
        val out = JSONArray()
        list.take(15).forEach { out.put(it) }
        return out.toString()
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
