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

/**
 * التنزيل والتسطيب عن طريق PackageInstaller.
 * من Android 12: التحديث بيتسطب من غير ما حد يدوس (لو المتجر هو اللي مسطب التطبيق).
 * الأقدم من كده: بيطلع للمستخدم شاشة "تحديث" يوافق عليها.
 */
object Installer {
    private const val CHANNEL = "updates"

    fun download(ctx: Context, app: Store.App, progress: ((Int) -> Unit)? = null): File {
        val dir = File(ctx.cacheDir, "apk").apply { mkdirs() }
        val file = File(dir, "${app.id}-${app.versionCode}.apk")
        val tmp = File(dir, file.name + ".part")
        var url = URL(app.apkUrl)
        var c: HttpURLConnection
        var hops = 0
        // GitHub بيحوّل التنزيل لسيرفر تاني (redirect)
        while (true) {
            c = url.openConnection() as HttpURLConnection
            c.instanceFollowRedirects = false
            c.connectTimeout = 20000
            c.readTimeout = 60000
            c.setRequestProperty("User-Agent", "ShabanaStore")
            val code = c.responseCode
            if (code in 300..399 && hops++ < 5) {
                url = URL(url, c.getHeaderField("Location"))
                c.disconnect()
                continue
            }
            if (code !in 200..299) throw Exception("HTTP $code")
            break
        }
        try {
            val total = c.contentLengthLong.takeIf { it > 0 } ?: app.size
            var done = 0L
            var last = -1
            c.inputStream.use { input ->
                tmp.outputStream().use { out ->
                    val buf = ByteArray(64 * 1024)
                    while (true) {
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
        } finally {
            c.disconnect()
        }
        file.delete()
        if (!tmp.renameTo(file)) throw Exception("مش قادر يحفظ الملف")
        return file
    }

    fun install(ctx: Context, file: File, app: Store.App) {
        val installer = ctx.packageManager.packageInstaller
        val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL)
        params.setAppPackageName(app.pkg)
        params.setSize(file.length())
        if (Build.VERSION.SDK_INT >= 26) params.setInstallReason(PackageManager.INSTALL_REASON_USER)
        if (Build.VERSION.SDK_INT >= 31) {
            params.setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED)
        }
        if (Build.VERSION.SDK_INT >= 34) {
            // المتجر يبقى "صاحب التحديثات" للتطبيق ده
            try { params.setRequestUpdateOwnership(true) } catch (_: Throwable) {}
        }
        val id = installer.createSession(params)
        installer.openSession(id).use { session ->
            file.inputStream().use { input ->
                session.openWrite("base.apk", 0, file.length()).use { out ->
                    input.copyTo(out, 64 * 1024)
                    session.fsync(out)
                }
            }
            val intent = Intent(ctx, InstallReceiver::class.java)
                .putExtra("pkg", app.pkg)
                .putExtra("name", app.name)
                .putExtra("file", file.absolutePath)
            var flags = PendingIntent.FLAG_UPDATE_CURRENT
            if (Build.VERSION.SDK_INT >= 31) flags = flags or PendingIntent.FLAG_MUTABLE
            val pending = PendingIntent.getBroadcast(ctx, id, intent, flags)
            session.commit(pending.intentSender)
        }
    }

    fun canInstall(ctx: Context) =
        Build.VERSION.SDK_INT < 26 || ctx.packageManager.canRequestPackageInstalls()

    // ---------- الإشعارات ----------

    private fun channel(ctx: Context) {
        if (Build.VERSION.SDK_INT >= 26) {
            val nm = ctx.getSystemService(NotificationManager::class.java)
            if (nm.getNotificationChannel(CHANNEL) == null) {
                nm.createNotificationChannel(
                    NotificationChannel(CHANNEL, "تحديثات التطبيقات", NotificationManager.IMPORTANCE_DEFAULT)
                )
            }
        }
    }

    @Suppress("DEPRECATION")
    fun notify(ctx: Context, id: Int, title: String, text: String, tap: PendingIntent?) {
        try {
            channel(ctx)
            val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(ctx, CHANNEL) else Notification.Builder(ctx)
            b.setSmallIcon(android.R.drawable.stat_sys_download_done)
                .setContentTitle(title)
                .setContentText(text)
                .setAutoCancel(true)
            if (tap != null) b.setContentIntent(tap)
            ctx.getSystemService(NotificationManager::class.java).notify(id, b.build())
        } catch (_: SecurityException) {
            // صلاحية الإشعارات مقفولة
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
        val nid = pkg.hashCode()
        when (status) {
            PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                val confirm = (intent.getParcelableExtra<Intent>(Intent.EXTRA_INTENT) ?: return)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                if (MainActivity.visible) {
                    ctx.startActivity(confirm)
                } else {
                    var flags = PendingIntent.FLAG_UPDATE_CURRENT
                    if (Build.VERSION.SDK_INT >= 23) flags = flags or PendingIntent.FLAG_IMMUTABLE
                    val tap = PendingIntent.getActivity(ctx, nid, confirm, flags)
                    Installer.notify(ctx, nid, "تحديث $name جاهز", "اضغط علشان تسطّبه", tap)
                }
                MainActivity.send("status", mapOf("package" to pkg, "status" to "confirm"))
            }
            PackageInstaller.STATUS_SUCCESS -> {
                intent.getStringExtra("file")?.let { java.io.File(it).delete() }
                if (!MainActivity.visible) {
                    Installer.notify(ctx, nid, "$name اتحدّث", "النسخة الجديدة جاهزة", null)
                }
                MainActivity.send("status", mapOf("package" to pkg, "status" to "done"))
            }
            else -> {
                intent.getStringExtra("file")?.let { java.io.File(it).delete() }
                val msg = intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE) ?: ""
                if (status != PackageInstaller.STATUS_FAILURE_ABORTED && !MainActivity.visible) {
                    Installer.notify(ctx, nid, "تحديث $name مانجحش", msg, null)
                }
                MainActivity.send(
                    "status",
                    mapOf(
                        "package" to pkg,
                        "status" to if (status == PackageInstaller.STATUS_FAILURE_ABORTED) "cancelled" else "failed",
                        "message" to failureText(status, msg),
                    )
                )
            }
        }
    }

    private fun failureText(status: Int, msg: String) = when (status) {
        PackageInstaller.STATUS_FAILURE_CONFLICT ->
            "التطبيق المتسطب متوقّع بمفتاح تاني. امسحه وسطّبه من المتجر مرة واحدة."
        PackageInstaller.STATUS_FAILURE_STORAGE -> "المساحة مش كفاية"
        PackageInstaller.STATUS_FAILURE_INCOMPATIBLE -> "التطبيق مش متوافق مع الجهاز ده"
        PackageInstaller.STATUS_FAILURE_ABORTED -> "اتلغى"
        else -> if (msg.contains("signature", true) || msg.contains("UPDATE_INCOMPATIBLE"))
            "التطبيق المتسطب متوقّع بمفتاح تاني. امسحه وسطّبه من المتجر مرة واحدة."
        else "فشل التسطيب: $msg"
    }
}
