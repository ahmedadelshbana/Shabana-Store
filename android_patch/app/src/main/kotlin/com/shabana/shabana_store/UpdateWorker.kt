package com.shabana.shabana_store

import android.app.NotificationManager
import android.content.Context
import android.content.pm.ServiceInfo
import android.os.Build
import androidx.work.Constraints
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.ExistingWorkPolicy
import androidx.work.ForegroundInfo
import androidx.work.NetworkType
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.OutOfQuotaPolicy
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import java.util.concurrent.TimeUnit

/** بيشيك كل كام ساعة، ولو فيه تحديث لأي تطبيق متسطب بينزّله ويسطّبه لوحده. */
class UpdateWorker(ctx: Context, params: WorkerParameters) : Worker(ctx, params) {

    private val progressId = 7301

    override fun doWork(): Result {
        val ctx = applicationContext
        val manual = inputData.getBoolean("manual", false)
        val apps = try {
            Store.load(ctx, refresh = true)
        } catch (e: Exception) {
            return if (manual) Result.success() else Result.retry()
        }
        MainActivity.send("refreshed", null)
        if (!Store.isAuto(ctx) && !manual) return Result.success()
        if (!Installer.canInstall(ctx)) {
            // التحديثات واقفة بسبب الصلاحية: نبلّغ مرة في اليوم بدل ما نسكت
            val pending = apps.count { it.hasUpdate }
            val last = Store.prefs(ctx).getLong("permNotifiedAt", 0)
            if (pending > 0 && System.currentTimeMillis() - last > 86_400_000L) {
                Store.prefs(ctx).edit().putLong("permNotifiedAt", System.currentTimeMillis()).apply()
                Installer.notify(
                    ctx, 7303,
                    Store.t(ctx, "التحديثات التلقائية واقفة", "Auto-updates are paused"),
                    Store.t(ctx, "فيه $pending تحديث. اسمح للمتجر يسطّب التطبيقات.", "$pending update(s) waiting. Allow the store to install apps."),
                    null
                )
            }
            return Result.success()
        }

        // كل تحديث بيروح لنفس الطابور اللي فيه التنزيلات اليدوية، فمفيش تطبيق يتنزّل مرتين
        val updates = apps.filter { it.hasUpdate }.sortedBy { if (it.pkg == ctx.packageName) 1 else 0 }
        for (app in updates) InstallWorker.start(ctx, app.id, auto = true)
        return Result.success()
    }

    private fun info(title: String, pct: Int): ForegroundInfo {
        val n = Installer.builder(applicationContext, Installer.CHANNEL_PROGRESS)
            .setSmallIcon(android.R.drawable.stat_sys_download)
            .setContentTitle(title)
            .setContentText(if (pct > 0) "$pct%" else "")
            .setProgress(100, pct, pct == 0)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(Installer.openApp(applicationContext))
            .build()
        return if (Build.VERSION.SDK_INT >= 29) {
            ForegroundInfo(progressId, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
        } else {
            ForegroundInfo(progressId, n)
        }
    }

    // مطلوبة للتشييك السريع (expedited) على الأجهزة الأقدم من Android 12
    override fun getForegroundInfo(): ForegroundInfo =
        info(Store.t(applicationContext, "بيشيك على التحديثات", "Checking for updates"), 0)

    private fun showProgress(title: String, pct: Int) {
        val i = info(title, pct)
        try {
            // خدمة في المقدمة علشان التنزيلات الكبيرة ماتتقطعش
            setForegroundAsync(i)
        } catch (_: Throwable) {
            try {
                applicationContext.getSystemService(NotificationManager::class.java).notify(progressId, i.notification)
            } catch (_: SecurityException) {
            }
        }
    }

    private fun cancelProgress() {
        applicationContext.getSystemService(NotificationManager::class.java).cancel(progressId)
    }

    companion object {
        private fun constraints(ctx: Context) = Constraints.Builder()
            .setRequiredNetworkType(if (Store.wifiOnly(ctx)) NetworkType.UNMETERED else NetworkType.CONNECTED)
            .build()

        /** replace = true لما الإعدادات تتغير. */
        fun schedule(ctx: Context, replace: Boolean = false) {
            val hours = Store.interval(ctx).toLong().coerceIn(1, 24)
            val req = PeriodicWorkRequestBuilder<UpdateWorker>(hours, TimeUnit.HOURS)
                .setConstraints(constraints(ctx))
                .setInitialDelay(15, TimeUnit.MINUTES)
                .build()
            WorkManager.getInstance(ctx).enqueueUniquePeriodicWork(
                "auto-update",
                if (replace) ExistingPeriodicWorkPolicy.CANCEL_AND_REENQUEUE else ExistingPeriodicWorkPolicy.KEEP,
                req
            )
        }

        /** تشييك دلوقتي. manual = true من زرار "شيّك دلوقتي"، false لما المتجر يتفتح. */
        fun checkNow(ctx: Context, manual: Boolean = true) {
            val req = OneTimeWorkRequestBuilder<UpdateWorker>()
                .setInputData(androidx.work.workDataOf("manual" to manual))
                .setConstraints(Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build())
                .setExpedited(OutOfQuotaPolicy.RUN_AS_NON_EXPEDITED_WORK_REQUEST)
                .build()
            WorkManager.getInstance(ctx).enqueueUniqueWork("check-now", ExistingWorkPolicy.REPLACE, req)
        }
    }
}

/**
 * تنزيل يدوي من المتجر: بيشتغل كخدمة في المقدمة علشان التنزيل مايقفش لما
 * التطبيق يتقفل أو الشاشة تتطفي. لو اتقطع بيكمّل من الجزء اللي نزل.
 */
class InstallWorker(ctx: Context, params: WorkerParameters) : Worker(ctx, params) {

    override fun doWork(): Result {
        val ctx = applicationContext
        val id = inputData.getString("id") ?: return Result.failure()
        val auto = inputData.getBoolean("auto", false)
        var app = try {
            Store.load(ctx, refresh = false).first { it.id == id }
        } catch (e: Exception) {
            return Result.failure()
        }
        stopPkg = app.pkg
        show(Store.t(ctx, "مستني دوره: ${app.name}", "Queued: ${app.name}"), 0)

        // المتجر نفسه بيستنى لحد ما كل التنزيلات التانية تخلص (تحديثه بيقفل البرنامج)
        if (app.pkg == ctx.packageName) {
            val end = System.currentTimeMillis() + 30 * 60 * 1000L
            while (System.currentTimeMillis() < end && !isStopped && othersPending(ctx, id)) Thread.sleep(2000)
        }

        // الطابور: واحد بس في المرة
        while (!Installer.queueLock.tryLock(1, java.util.concurrent.TimeUnit.SECONDS)) {
            if (isStopped) return Result.success()
        }
        var result = Result.success()
        try {
            if (isStopped) return Result.success()
            // ممكن يكون اتسطب خلاص (مثلاً اتداس مرتين أو التحديث التلقائي سبقه)
            app = try { Store.load(ctx, refresh = false).first { it.id == id } } catch (_: Exception) { app }
            if (app.installedCode >= app.versionCode && app.versionCode > 0) {
                Events.log("skip ${app.id}: already ${app.installedCode}")
                Events.status(ctx, app.pkg, "done")
                return Result.success()
            }
            val title = if (app.installedCode > 0) Store.t(ctx, "بيحدّث ${app.name}", "Updating ${app.name}")
                else Store.t(ctx, "بينزّل ${app.name}", "Downloading ${app.name}")
            show(title, 0)
            val started = Installer.downloadAndInstall(ctx, app, auto) { pct ->
                if (pct % 5 == 0) show(title, pct)
            }
            if (started) {
                show(Store.t(ctx, "بيسطّب ${app.name}", "Installing ${app.name}"), 100)
                // نستنى النتيجة قبل ما نسيب الطابور (حتى لو مستني موافقتك)
                Installer.awaitResult(app.pkg, 30 * 60 * 1000L) { isStopped }
            } else {
                Events.log("install ${app.id}: already running")
            }
        } catch (_: Installer.Cancelled) {
            Events.status(ctx, app.pkg, "cancelled")
        } catch (e: java.io.IOException) {
            // النت وقع: نكمّل من مكاننا لما يرجع (لحد 5 محاولات)
            if (runAttemptCount < 5) {
                Events.status(ctx, app.pkg, "queued", Store.t(ctx, "مستني النت…", "Waiting for network…"))
                result = Result.retry()
            } else {
                Events.status(ctx, app.pkg, "failed", e.message ?: Store.t(ctx, "فشل التنزيل", "Download failed"))
            }
        } catch (e: Exception) {
            Events.status(ctx, app.pkg, "failed", e.message ?: Store.t(ctx, "فشل التنزيل", "Download failed"))
        } finally {
            Installer.queueLock.unlock()
            ctx.getSystemService(NotificationManager::class.java).cancel(PROGRESS_ID)
        }
        return result
    }

    private fun othersPending(ctx: Context, selfId: String): Boolean = try {
        val wm = WorkManager.getInstance(ctx)
        Store.load(ctx, refresh = false).filter { it.id != selfId }.any { a ->
            wm.getWorkInfosForUniqueWork("install-${a.id}").get().any {
                it.state == androidx.work.WorkInfo.State.RUNNING || it.state == androidx.work.WorkInfo.State.ENQUEUED
            }
        }
    } catch (_: Exception) { false }

    private var stopPkg: String? = null

    private fun info(title: String, pct: Int): ForegroundInfo {
        val b = Installer.builder(applicationContext, Installer.CHANNEL_PROGRESS)
        // زرار "إيقاف" في الإشعار
        stopPkg?.let { pkg ->
            var flags = android.app.PendingIntent.FLAG_UPDATE_CURRENT
            if (Build.VERSION.SDK_INT >= 23) flags = flags or android.app.PendingIntent.FLAG_IMMUTABLE
            val pi = android.app.PendingIntent.getBroadcast(
                applicationContext, pkg.hashCode(),
                android.content.Intent(applicationContext, CancelReceiver::class.java).putExtra("pkg", pkg), flags
            )
            @Suppress("DEPRECATION")
            b.addAction(android.app.Notification.Action.Builder(
                android.R.drawable.ic_menu_close_clear_cancel, Store.t(applicationContext, "إيقاف", "Stop"), pi
            ).build())
        }
        val n = b
            .setSmallIcon(android.R.drawable.stat_sys_download)
            .setContentTitle(title)
            .setContentText(if (pct in 1..99) "$pct%" else "")
            .setProgress(100, pct, pct == 0)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(Installer.openApp(applicationContext))
            .build()
        return if (Build.VERSION.SDK_INT >= 29) {
            ForegroundInfo(PROGRESS_ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
        } else {
            ForegroundInfo(PROGRESS_ID, n)
        }
    }

    override fun getForegroundInfo(): ForegroundInfo =
        info(Store.t(applicationContext, "بينزّل", "Downloading"), 0)

    private fun show(title: String, pct: Int) {
        try { setForegroundAsync(info(title, pct)) } catch (_: Throwable) {}
    }

    companion object {
        private const val PROGRESS_ID = 7302

        /** نفس التطبيق مايدخلش الطابور مرتين (KEEP) */
        fun start(ctx: Context, id: String, auto: Boolean = false) {
            val req = OneTimeWorkRequestBuilder<InstallWorker>()
                .setInputData(androidx.work.workDataOf("id" to id, "auto" to auto))
                .setConstraints(Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build())
                .setExpedited(OutOfQuotaPolicy.RUN_AS_NON_EXPEDITED_WORK_REQUEST)
                .build()
            WorkManager.getInstance(ctx).enqueueUniqueWork("install-$id", ExistingWorkPolicy.KEEP, req)
        }

        fun pending(ctx: Context, id: String): Boolean = try {
            WorkManager.getInstance(ctx).getWorkInfosForUniqueWork("install-$id").get().any {
                it.state == androidx.work.WorkInfo.State.RUNNING || it.state == androidx.work.WorkInfo.State.ENQUEUED
            }
        } catch (_: Exception) { false }
    }
}


/** زرار "إيقاف" في إشعار التنزيل */
class CancelReceiver : android.content.BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: android.content.Intent) {
        val pkg = intent.getStringExtra("pkg") ?: return
        val pending = goAsync()
        Thread {
            try { Installer.cancel(ctx, pkg) } finally { pending.finish() }
        }.start()
    }
}

/**
 * أي تطبيق من تطبيقاتنا (أو أي حد) يقدر يطلب من المتجر يشيّك على التحديثات وهو مقفول:
 * am broadcast -a com.shabana.store.CHECK -n com.shabana.shabana_store/.CheckReceiver
 */
class CheckReceiver : android.content.BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: android.content.Intent) {
        if (!Store.isAuto(ctx)) return
        Events.log("check requested by broadcast")
        UpdateWorker.checkNow(ctx, manual = false)
    }
}
