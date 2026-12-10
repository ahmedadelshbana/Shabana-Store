# Shabana Store

متجر تطبيقات شبانة لـ Android TV والموبايل. بيسطّب التطبيقات وبيحدّثها لوحده.

**آخر نسخة من المتجر:** من صفحة [Releases](../../releases) نزّل `store.apk` من آخر release اسمه `store-…`.

## إزاي شغال
- `apps.json`: قائمة التطبيقات (الاسم، الـ package، الوصف، الأيقونة).
- كل تطبيق بيترفع هنا كـ release: الـ tag = `<id>-<رقم الـ build>`، والملف = `<id>.apk`.
- المتجر بيشيك كل 3 ساعات، ولو لقى رقم build أكبر من المتسطب بينزّل التحديث ويسطّبه.
  - Android 12 أو أحدث: بيتسطب من غير ما حد يدوس (لو المتجر هو اللي مسطب التطبيق).
  - أقدم من كده: بيطلع إشعار "تحديث جاهز" تدوس عليه.

## إضافة تطبيق جديد
1. ضيفه في `apps.json` وحط أيقونته في `icons/`.
2. في الـ workflow بتاعه: build بـ `--build-number=${{ github.run_number }}`، والتوقيع بالمفتاح الثابت، وبعدها خطوة النشر (`gh release create <id>-<run_number> <id>.apk -R ahmedadelshbana/shabana-store`) بالـ secret `STORE_TOKEN`.

## الـ Secrets
- هنا: `KEYSTORE_B64` و`KEYSTORE_PASSWORD`.
- في كل repo تطبيق: نفس الاتنين + `STORE_TOKEN` (توكن ليه صلاحية Contents: write على الـ repo ده).
