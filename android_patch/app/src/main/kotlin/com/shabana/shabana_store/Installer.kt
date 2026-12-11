package com.shabana.shabana_store

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller
import android.content.pm.PackageManager
import android.os.Build
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.util.Collections

/**
 * التنزيل والتسطيب عن طريق PackageInstaller.
 * Android 12+: التحديث بيتسطب من غير ما حد يدوس (لو المتجر هو اللي مسطب التطبيق).
 * الأقدم: بيطلع للمستخدم شاشة "تحديث" يوافق عليها.
 */
object Installer {
    const val CHANNEL = "updates"
    const val CHANNEL_PROGRESS = "progress"

    /**
     * التطبيقات اللي شغالين عليها: من أول التنزيل لحد ما نتيجة التسطيب توصل.
     * القيمة = آخر مرة حصل فيها تقدّم. لو عدّى 5 دقايق من غير أي تقدّم نعتبره وقف.
     * (وهو مستني موافقتك بنستنى لحد 30 دقيقة)
     */
    private val busy = java.util.concurrent.ConcurrentHashMap<String, Long>()
    private val sessions = java.util.concurrent.ConcurrentHashMap<String, Int>()
    private val cancelRequested: MutableSet<String> = Collections.synchronizedSet(HashSet())
    private const val STALE_MS = 5 * 60 * 1000L
    private const val STALE_CONFIRM_MS = 30 * 60 * 1000L

    class Cancelled : Exception("cancelled")

    fun isBusy(pkg: String): Boolean {
        val t = busy[pkg] ?: return false
        val limit = if (sessions.containsKey(pkg)) STALE_CONFIRM_MS else STALE_MS
        if (System.currentTimeMillis() - t > limit) { finish(pkg); return false }
        return true
    }

    /** بيتنده لما نتيجة التسطيب توصل (نجاح أو فشل أو إلغاء) */
    /** طابور واحد لكل التنزيلات: تطبيق ورا التاني (عادل = بالترتيب) */
    val queueLock = java.util.concurrent.locks.ReentrantLock(true)

    /** نتيجة التسطيب (بتتفتح لما InstallReceiver يستلم النتيجة) */
    private val results = java.util.concurrent.ConcurrentHashMap<String, java.util.concurrent.CountDownLatch>()

    /** بيستنى نتيجة التسطيب، علشان التطبيق اللي بعده مايبدأش وده لسه مستني موافقتك */
    fun awaitResult(pkg: String, timeoutMs: Long, stopped: () -> Boolean): Boolean {
        val latch = results[pkg] ?: return true
        val end = System.currentTimeMillis() + timeoutMs
        while (System.currentTimeMillis() < end) {
            if (latch.await(1, java.util.concurrent.TimeUnit.SECONDS)) return true
            if (stopped()) return false
            if (!busy.containsKey(pkg)) return true
        }
        return false
    }

    fun finish(pkg: String) {
        results.remove(pkg)?.countDown()
        busy.remove(pkg)
        sessions.remove(pkg)
        cancelRequested.remove(pkg)
    }

    /** إلغاء: لو بينزّل يوقف، ولو مستني الموافقة يلغي الجلسة */
    fun cancel(ctx: Context, pkg: String) {
        if (!busy.containsKey(pkg)) {
            // لسه في الطابور: نشيله من WorkManager
            try {
                val id = Store.load(ctx, refresh = false).firstOrNull { it.pkg == pkg }?.id
                if (id != null) androidx.work.WorkManager.getInstance(ctx).cancelUniqueWork("install-$id")
            } catch (_: Exception) {}
            Events.status(ctx, pkg, "cancelled")
            return
        }
        val sid = sessions[pkg]
        if (sid != null) {
            try { ctx.packageManager.packageInstaller.abandonSession(sid) } catch (_: Exception) {}
            finish(pkg)
            Events.status(ctx, pkg, "cancelled")
        } else {
            cancelRequested.add(pkg)
        }
    }

    /** بينزّل ويسطّب. بيرجع false لو التطبيق ده شغالين عليه أصلاً. */
    fun downloadAndInstall(ctx: Context, app: Store.App, auto: Boolean, progress: ((Int) -> Unit)?): Boolean {
        if (isBusy(app.pkg)) return false
        if (busy.putIfAbsent(app.pkg, System.currentTimeMillis()) != null) return false
        cancelRequested.remove(app.pkg)
        try {
            Events.started(ctx, app, auto)
            val file = download(ctx, app) { pct ->
                busy[app.pkg] = System.currentTimeMillis() // لسه شغال
                Events.progress(ctx, app.pkg, pct)
                progress?.invoke(pct)
            }
            verify(ctx, file, app)
            Events.status(ctx, app.pkg, "installing")
            install(ctx, file, app, auto)
            // busy بيتشال في InstallReceiver لما النتيجة توصل
            return true
        } catch (e: Exception) {
            finish(app.pkg)
            throw e
        }
    }

    private fun download(ctx: Context, app: Store.App, progress: ((Int) -> Unit)?): File {
        val dir = File(ctx.cacheDir, "apk").apply { mkdirs() }
        dir.listFiles()?.forEach { if (System.currentTimeMillis() - it.lastModified() > 86_400_000) it.delete() }
        val file = File(dir, "${app.id}-${app.versionCode}.apk")
        if (app.size > 0 && file.length() == app.size) return file // متنزّل قبل كده (verify بيتأكد منه)
        val tmp = File(dir, file.name + ".part")
        // لو فيه جزء متنزّل قبل كده (التطبيق اتقفل في النص) نكمّل منه بدل ما نبدأ من الصفر
        var have = if (tmp.exists() && (app.size <= 0 || tmp.length() < app.size)) tmp.length() else 0L
        if (have == 0L) tmp.delete() else Events.log("resume ${app.id} from $have bytes")
        var url = URL(app.apkUrl)
        var c: HttpURLConnection
        var hops = 0
        while (true) { // GitHub بيحوّل التنزيل لسيرفر تاني
            c = url.openConnection() as HttpURLConnection
            c.instanceFollowRedirects = false
            c.connectTimeout = 20000
            c.readTimeout = 60000
            c.setRequestProperty("User-Agent", "ShabanaStore")
            if (have > 0) c.setRequestProperty("Range", "bytes=$have-")
            val code = c.responseCode
            if (code == 416 && have > 0) { // الجزء المحفوظ مش مناسب: نمسحه ونبدأ من الأول
                c.disconnect()
                tmp.delete()
                have = 0
                continue
            }
            if (code in 300..399 && hops++ < 6) {
                url = URL(url, c.getHeaderField("Location"))
                c.disconnect()
                continue
            }
            if (code !in 200..299) throw Exception("HTTP $code")
            break
        }
        try {
            val resumed = c.responseCode == 206 && have > 0
            if (!resumed) have = 0
            val total = if (resumed) have + c.contentLengthLong.coerceAtLeast(0)
                else (c.contentLengthLong.takeIf { it > 0 } ?: app.size)
            var done = have
            var last = -1
            c.inputStream.use { input ->
                java.io.FileOutputStream(tmp, resumed).use { out ->
                    val buf = ByteArray(128 * 1024)
                    while (true) {
                        if (cancelRequested.remove(app.pkg)) { tmp.delete(); throw Cancelled() }
                        val n = input.read(buf)
                        if (n < 0) break
                        out.write(buf, 0, n)
                        done += n
                        if (total > 0) {
                            val pct = (done * 100 / total).toInt()
                            if (pct != last) { last = pct; progress?.invoke(pct) }
                        }
                    }
                }
            }
            if (app.size > 0 && done != app.size) {
                if (done > app.size) tmp.delete() // الجزء بايظ، نبدأ من الأول المرة الجاية
                throw Exception(Store.t(ctx, "التنزيل اتقطع، جرّب تاني", "Download interrupted, try again"))
            }
        } finally {
            c.disconnect()
        }
        file.delete()
        if (!tmp.renameTo(file)) throw Exception("rename failed")
        return file
    }

    /**
     * قبل التسطيب: نتأكد إن الملف سليم
     * 1) الـ sha256 بتاع GitHub (لو موجود)
     * 2) إنه APK فعلاً لنفس التطبيق ونفس رقم النسخة
     */
    private fun verify(ctx: Context, file: File, app: Store.App) {
        val bad = Store.t(ctx, "الملف المتنزّل مش سليم، هنزّله تاني", "Downloaded file is damaged, it will be downloaded again")
        if (app.sha256.isNotEmpty()) {
            val md = java.security.MessageDigest.getInstance("SHA-256")
            file.inputStream().use { input ->
                val buf = ByteArray(256 * 1024)
                while (true) { val n = input.read(buf); if (n < 0) break; md.update(buf, 0, n) }
            }
            val hex = md.digest().joinToString("") { "%02x".format(it) }
            if (!hex.equals(app.sha256, ignoreCase = true)) {
                file.delete()
                Events.log("sha256 mismatch ${app.id}")
                throw Exception(bad)
            }
        }
        @Suppress("DEPRECATION")
        val info = try { ctx.packageManager.getPackageArchiveInfo(file.path, 0) } catch (_: Exception) { null }
        if (info == null || info.packageName != app.pkg) {
            file.delete()
            Events.log("archive check failed ${app.id}: ${info?.packageName}")
            throw Exception(bad)
        }
    }

    private fun install(ctx: Context, file: File, app: Store.App, auto: Boolean) {
        val installer = ctx.packageManager.packageInstaller
        val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL)
        params.setAppPackageName(app.pkg)
        params.setSize(file.length())
        if (Build.VERSION.SDK_INT >= 26) params.setInstallReason(PackageManager.INSTALL_REASON_USER)
        if (Build.VERSION.SDK_INT >= 31) {
            params.setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED)
        }
        if (Build.VERSION.SDK_INT >= 34) {
            try { params.setRequestUpdateOwnership(true) } catch (_: Throwable) {}
        }
        val id = installer.createSession(params)
        sessions[app.pkg] = id
        results[app.pkg] = java.util.concurrent.CountDownLatch(1)
        try {
            installer.openSession(id).use { session ->
                file.inputStream().use { input ->
                    session.openWrite("base.apk", 0, file.length()).use { out ->
                        input.copyTo(out, 128 * 1024)
                        session.fsync(out)
                    }
                }
                val intent = Intent(ctx, InstallReceiver::class.java)
                    .putExtra("pkg", app.pkg)
                    .putExtra("name", app.name)
                    .putExtra("version", app.versionName)
                    .putExtra("auto", auto)
                    .putExtra("file", file.absolutePath)
                var flags = PendingIntent.FLAG_UPDATE_CURRENT
                if (Build.VERSION.SDK_INT >= 31) flags = flags or PendingIntent.FLAG_MUTABLE
                val pending = PendingIntent.getBroadcast(ctx, id, intent, flags)
                session.commit(pending.intentSender)
            }
        } catch (e: Exception) {
            try { installer.abandonSession(id) } catch (_: Exception) {}
            throw e
        }
    }

    /** التطبيقات اللي ظهرلها شاشة الموافقة (علشان نفرّق بين "المستخدم لغى" و"الجهاز رفض") */
    val confirmShown: MutableSet<String> = Collections.synchronizedSet(HashSet())

    /** خطة بديلة: نفتح شاشة التسطيب العادية بتاعة النظام */
    fun installViaIntent(ctx: Context, file: File, name: String): Boolean {
        if (!file.exists()) return false
        return try {
            val uri = androidx.core.content.FileProvider.getUriForFile(ctx, ctx.packageName + ".files", file)
            val i = Intent(Intent.ACTION_VIEW)
                .setDataAndType(uri, "application/vnd.android.package-archive")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
            if (MainActivity.visible) {
                ctx.startActivity(i)
            } else {
                var flags = PendingIntent.FLAG_UPDATE_CURRENT
                if (Build.VERSION.SDK_INT >= 23) flags = flags or PendingIntent.FLAG_IMMUTABLE
                notify(ctx, name.hashCode(), Store.t(ctx, "تحديث $name جاهز", "$name update ready"),
                    Store.t(ctx, "اضغط علشان تسطّبه", "Tap to install"),
                    PendingIntent.getActivity(ctx, name.hashCode(), i, flags))
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    fun canInstall(ctx: Context) =
        Build.VERSION.SDK_INT < 26 || ctx.packageManager.canRequestPackageInstalls()

    // ---------- الإشعارات ----------

    fun channels(ctx: Context) {
        if (Build.VERSION.SDK_INT >= 26) {
            val nm = ctx.getSystemService(NotificationManager::class.java)
            nm.createNotificationChannel(
                NotificationChannel(
                    CHANNEL, Store.t(ctx, "تحديثات التطبيقات", "App updates"),
                    NotificationManager.IMPORTANCE_DEFAULT
                )
            )
            nm.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_PROGRESS, Store.t(ctx, "التنزيل في الخلفية", "Background downloads"),
                    NotificationManager.IMPORTANCE_LOW
                )
            )
        }
    }

    @Suppress("DEPRECATION")
    fun builder(ctx: Context, channel: String): Notification.Builder {
        channels(ctx)
        return if (Build.VERSION.SDK_INT >= 26) Notification.Builder(ctx, channel) else Notification.Builder(ctx)
    }

    fun openApp(ctx: Context): PendingIntent {
        val i = Intent(ctx, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= 23) flags = flags or PendingIntent.FLAG_IMMUTABLE
        return PendingIntent.getActivity(ctx, 0, i, flags)
    }

    fun notify(ctx: Context, id: Int, title: String, text: String, tap: PendingIntent?) {
        try {
            val b = builder(ctx, CHANNEL)
                .setSmallIcon(android.R.drawable.stat_sys_download_done)
                .setContentTitle(title)
                .setContentText(text)
                .setAutoCancel(true)
                .setContentIntent(tap ?: openApp(ctx))
            ctx.getSystemService(NotificationManager::class.java).notify(id, b.build())
        } catch (_: SecurityException) {
        }
    }
}

/** نتيجة التسطيب بترجع هنا. */
class InstallReceiver : BroadcastReceiver() {
    @Suppress("DEPRECATION")
    override fun onReceive(ctx: Context, intent: Intent) {
        val status = intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)
        val pkg = intent.getStringExtra("pkg") ?: ""
        val name = intent.getStringExtra("name") ?: pkg
        val version = intent.getStringExtra("version") ?: ""
        val auto = intent.getBooleanExtra("auto", false)
        val nid = pkg.hashCode()
        val t = { ar: String, en: String -> Store.t(ctx, ar, en) }
        when (status) {
            PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                Installer.confirmShown.add(pkg)
                val confirm = (intent.getParcelableExtra<Intent>(Intent.EXTRA_INTENT) ?: return)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                if (MainActivity.visible) {
                    ctx.startActivity(confirm)
                } else {
                    var flags = PendingIntent.FLAG_UPDATE_CURRENT
                    if (Build.VERSION.SDK_INT >= 23) flags = flags or PendingIntent.FLAG_IMMUTABLE
                    val tap = PendingIntent.getActivity(ctx, nid, confirm, flags)
                    Installer.notify(ctx, nid, t("تحديث $name جاهز", "$name update ready"),
                        t("اضغط علشان تسطّبه", "Tap to install"), tap)
                }
                Events.status(ctx, pkg, "confirm")
            }
            PackageInstaller.STATUS_SUCCESS -> {
                Installer.finish(pkg)
                Installer.confirmShown.remove(pkg)
                intent.getStringExtra("file")?.let { java.io.File(it).delete() }
                Store.addLog(ctx, name, version, auto)
                if (!MainActivity.visible) {
                    Installer.notify(ctx, nid, t("$name اتحدّث ✓", "$name updated ✓"),
                        t("النسخة $version جاهزة", "Version $version is ready"), null)
                }
                Events.status(ctx, pkg, "done")
            }
            else -> {
                Installer.finish(pkg)
                val msg = intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE) ?: ""
                val userCancelled = Installer.confirmShown.remove(pkg) && status == PackageInstaller.STATUS_FAILURE_ABORTED
                val hardFail = status == PackageInstaller.STATUS_FAILURE_CONFLICT ||
                    status == PackageInstaller.STATUS_FAILURE_STORAGE ||
                    status == PackageInstaller.STATUS_FAILURE_INCOMPATIBLE ||
                    msg.contains("signature", true) || msg.contains("UPDATE_INCOMPATIBLE")
                val path = intent.getStringExtra("file")
                // الجهاز رفض التسطيب الصامت (زي Xiaomi/HyperOS): نفتح شاشة التسطيب العادية
                if (!userCancelled && !hardFail && path != null &&
                    Installer.installViaIntent(ctx, java.io.File(path), name)) {
                    Events.status(ctx, pkg, "fallback")
                    return
                }
                path?.let { java.io.File(it).delete() }
                val text = failureText(ctx, status, msg) + " [${status}]"
                if (status != PackageInstaller.STATUS_FAILURE_ABORTED && !MainActivity.visible) {
                    Installer.notify(ctx, nid, t("تحديث $name مانجحش", "$name update failed"), text, null)
                }
                Events.status(
                    ctx, pkg,
                    if (status == PackageInstaller.STATUS_FAILURE_ABORTED) "cancelled" else "failed",
                    text,
                )
            }
        }
    }

    private fun failureText(ctx: Context, status: Int, msg: String): String {
        val t = { ar: String, en: String -> Store.t(ctx, ar, en) }
        val key = t(
            "النسخة المتسطبة متوقّعة بمفتاح تاني. امسحها وسطّبها من المتجر مرة واحدة.",
            "Installed copy has a different signature. Uninstall it once and install from the store."
        )
        return when (status) {
            PackageInstaller.STATUS_FAILURE_CONFLICT -> key
            PackageInstaller.STATUS_FAILURE_STORAGE -> t("المساحة مش كفاية", "Not enough storage")
            PackageInstaller.STATUS_FAILURE_INCOMPATIBLE -> t("مش متوافق مع الجهاز ده", "Not compatible with this device")
            PackageInstaller.STATUS_FAILURE_ABORTED -> t("اتلغى", "Cancelled")
            else -> if (msg.contains("signature", true) || msg.contains("UPDATE_INCOMPATIBLE")) key
            else t("فشل التسطيب", "Install failed") + if (msg.isNotEmpty()) ": $msg" else ""
        }
    }
}
