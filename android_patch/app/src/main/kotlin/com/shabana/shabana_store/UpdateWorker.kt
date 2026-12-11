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
        if ((!Store.isAuto(ctx) && !manual) || !Installer.canInstall(ctx)) return Result.success()

        // المتجر نفسه آخر واحد، لأن تحديثه بيقفل البرنامج
        val updates = apps.filter { it.hasUpdate && !Installer.isBusy(it.pkg) }
            .sortedBy { if (it.pkg == ctx.packageName) 1 else 0 }
        if (updates.isEmpty()) return Result.success()

        var failed = false
        for ((i, app) in updates.withIndex()) {
            val title = Store.t(ctx, "بيحدّث ${app.name}", "Updating ${app.name}") +
                if (updates.size > 1) " (${i + 1}/${updates.size})" else ""
            showProgress(title, 0)
            try {
                Installer.downloadAndInstall(ctx, app, auto = true) { pct ->
                    if (pct % 5 == 0) showProgress(title, pct)
                    MainActivity.send("progress", mapOf("package" to app.pkg, "progress" to pct))
                }
            } catch (_: Installer.Cancelled) {
                MainActivity.send("status", mapOf("package" to app.pkg, "status" to "cancelled"))
            } catch (e: Exception) {
                failed = true
                MainActivity.send(
                    "status",
                    mapOf("package" to app.pkg, "status" to "failed", "message" to (e.message ?: "error"), "auto" to true)
                )
            }
        }
        cancelProgress()
        return if (failed) Result.retry() else Result.success()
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
        val app = try {
            Store.load(ctx, refresh = false).first { it.id == id }
        } catch (e: Exception) {
            return Result.failure()
        }
        val title = Store.t(ctx, "بينزّل ${app.name}", "Downloading ${app.name}")
        show(title, 0)
        try {
            Installer.downloadAndInstall(ctx, app, auto = false) { pct ->
                if (pct % 5 == 0) show(title, pct)
                MainActivity.send("progress", mapOf("package" to app.pkg, "progress" to pct))
            }
        } catch (_: Installer.Cancelled) {
            MainActivity.send("status", mapOf("package" to app.pkg, "status" to "cancelled"))
        } catch (e: Exception) {
            MainActivity.send(
                "status",
                mapOf("package" to app.pkg, "status" to "failed",
                    "message" to (e.message ?: Store.t(ctx, "فشل التنزيل", "Download failed")))
            )
        }
        ctx.getSystemService(NotificationManager::class.java).cancel(PROGRESS_ID)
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

        fun start(ctx: Context, id: String) {
            val req = OneTimeWorkRequestBuilder<InstallWorker>()
                .setInputData(androidx.work.workDataOf("id" to id))
                .setConstraints(Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build())
                .setExpedited(OutOfQuotaPolicy.RUN_AS_NON_EXPEDITED_WORK_REQUEST)
                .build()
            WorkManager.getInstance(ctx).enqueueUniqueWork("install-$id", ExistingWorkPolicy.REPLACE, req)
        }
    }
}
