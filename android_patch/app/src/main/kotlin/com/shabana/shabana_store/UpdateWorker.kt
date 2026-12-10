package com.shabana.shabana_store

import android.content.Context
import androidx.work.Constraints
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.NetworkType
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import java.util.concurrent.TimeUnit

/** بيشيك كل 3 ساعات، ولو فيه تحديث لأي تطبيق متسطب بينزّله ويسطّبه لوحده. */
class UpdateWorker(ctx: Context, params: WorkerParameters) : Worker(ctx, params) {

    override fun doWork(): Result {
        val ctx = applicationContext
        if (!Store.isAuto(ctx) || !Installer.canInstall(ctx)) return Result.success()
        val apps = try {
            Store.load(ctx, refresh = true)
        } catch (e: Exception) {
            return Result.retry()
        }
        // المتجر نفسه آخر واحد، لأن تحديثه بيقفل البرنامج
        val updates = apps.filter { it.hasUpdate }.sortedBy { if (it.pkg == ctx.packageName) 1 else 0 }
        for (app in updates) {
            try {
                val file = Installer.download(ctx, app)
                Installer.install(ctx, file, app)
            } catch (_: Exception) {
                // نجرب تاني المرة الجاية
            }
        }
        return Result.success()
    }

    companion object {
        fun schedule(ctx: Context) {
            val req = PeriodicWorkRequestBuilder<UpdateWorker>(3, TimeUnit.HOURS)
                .setConstraints(Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build())
                .build()
            WorkManager.getInstance(ctx)
                .enqueueUniquePeriodicWork("auto-update", ExistingPeriodicWorkPolicy.KEEP, req)
        }
    }
}
