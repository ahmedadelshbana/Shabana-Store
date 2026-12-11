package com.shabana.shabana_store

import android.content.Context
import android.util.Log
import androidx.work.WorkInfo
import androidx.work.WorkManager
import org.json.JSONObject

/**
 * كل أحداث التنزيل والتسطيب بتعدّي من هنا:
 * 1) بتتبعت للواجهة لو مفتوحة
 * 2) بتتحفظ على الجهاز، علشان لو المتجر اتقفل ورجع يفتح يلاقي التنزيل زي ما هو
 */
object Events {
    private const val TAG = "ShabanaStore"
    private const val KEY = "downloads"

    @Synchronized
    private fun all(ctx: Context): JSONObject =
        try { JSONObject(Store.prefs(ctx).getString(KEY, "{}")!!) } catch (_: Exception) { JSONObject() }

    @Synchronized
    private fun save(ctx: Context, o: JSONObject) {
        Store.prefs(ctx).edit().putString(KEY, o.toString()).apply()
    }

    @Synchronized
    private fun update(ctx: Context, pkg: String, block: (JSONObject) -> Unit) {
        val o = all(ctx)
        val d = o.optJSONObject(pkg) ?: JSONObject().put("package", pkg)
        block(d)
        d.put("at", System.currentTimeMillis())
        o.put(pkg, d)
        // نسيب آخر 20 بس
        if (o.length() > 20) {
            val keys = o.keys().asSequence().toList()
                .sortedBy { o.optJSONObject(it)?.optLong("at") ?: 0 }
            keys.take(o.length() - 20).forEach { o.remove(it) }
        }
        save(ctx, o)
    }

    /** بداية تنزيل (يدوي أو تلقائي) */
    fun started(ctx: Context, app: Store.App, auto: Boolean) {
        update(ctx, app.pkg) {
            it.put("id", app.id).put("name", app.name).put("version", app.versionName)
                .put("state", "downloading").put("progress", 0).put("auto", auto).remove("error")
        }
        Log.i(TAG, "started ${app.id} auto=$auto")
        MainActivity.send("progress", mapOf("package" to app.pkg, "progress" to 0))
    }

    /** طابور: التنزيل مستني دوره في WorkManager */
    fun queued(ctx: Context, app: Store.App) {
        update(ctx, app.pkg) {
            it.put("id", app.id).put("name", app.name).put("version", app.versionName)
                .put("state", "queued").put("auto", false).remove("error")
        }
    }

    fun progress(ctx: Context, pkg: String, pct: Int) {
        if (pct % 5 == 0) update(ctx, pkg) { it.put("state", "downloading").put("progress", pct) }
        MainActivity.send("progress", mapOf("package" to pkg, "progress" to pct))
    }

    /** status: installing / confirm / done / failed / cancelled / fallback */
    fun status(ctx: Context, pkg: String, status: String, message: String? = null) {
        update(ctx, pkg) {
            it.put("state", status)
            if (message != null) it.put("error", message) else it.remove("error")
        }
        Log.i(TAG, "status $pkg $status ${message ?: ""}")
        val m = mutableMapOf<String, Any>("package" to pkg, "status" to status)
        if (message != null) m["message"] = message
        MainActivity.send("status", m)
    }

    fun log(msg: String) = Log.i(TAG, msg)

    fun clear(ctx: Context) {
        val o = all(ctx)
        val keep = JSONObject()
        o.keys().forEach { k ->
            val d = o.optJSONObject(k) ?: return@forEach
            if (d.optString("state") in listOf("queued", "downloading", "installing", "confirm")) keep.put(k, d)
        }
        save(ctx, keep)
    }

    /**
     * الحالة الحقيقية دلوقتي (للواجهة لما تفتح):
     * لو التنزيل مكتوب إنه شغال بس مفيش شغل فعلاً في WorkManager، يبقى اتقطع.
     */
    fun snapshot(ctx: Context): String {
        val o = all(ctx)
        val wm = WorkManager.getInstance(ctx)
        var changed = false
        o.keys().forEach { pkg ->
            val d = o.optJSONObject(pkg) ?: return@forEach
            val state = d.optString("state")
            if (state != "queued" && state != "downloading" && state != "installing") return@forEach
            val id = d.optString("id")
            val alive = Installer.isBusy(pkg) || try {
                val unique = if (d.optBoolean("auto")) listOf("auto-update", "check-now") else listOf("install-$id")
                unique.any { name ->
                    wm.getWorkInfosForUniqueWork(name).get().any {
                        it.state == WorkInfo.State.RUNNING || it.state == WorkInfo.State.ENQUEUED
                    }
                }
            } catch (_: Exception) { false }
            if (alive) {
                if (!Installer.isBusy(pkg) && state != "queued") d.put("state", "queued") // هيكمّل لوحده
            } else {
                d.put("state", "failed")
                d.put("error", Store.t(ctx, "التنزيل اتقطع. دوس إعادة المحاولة وهيكمّل من مكانه.",
                    "Download was interrupted. Tap retry to continue where it stopped."))
                changed = true
            }
        }
        if (changed) save(ctx, o)
        return o.toString()
    }
}
