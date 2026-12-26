# إدارة HG8145X6 (Idoom Fibre)

تطبيق Android (Flutter) بواجهة عربية داكنة (RTL) لإدارة راوتر **Huawei OptiXstar HG8145X6** مع إصلاح شامل لمحرك تسجيل الدخول.

## التحميل المباشر (APK)
[تحميل HG8145X6-Manager-fixed.apk (v1.0.0)](https://github.com/kaddourizakria-wq/hg8145x6-manager/releases/download/v1.0.0/HG8145X6-Manager-fixed.apk)

- **SHA-256**: `9caea4b1855f3f82d7a598810d8f15a3966a913c822caa95b9d1822ea6ca10f2`
- **الحجم**: ~48 MB

## أبرز الإصلاحات في محرك الدخول (`lib/services/hg8145x6_client.dart`)
- إيقاف `Keep-Alive` وإجبار `Connection: close` لمنع خطأ `empty-header`.
- محلل **Raw Socket** احتياطي عند إرجاع ترويسات غير قياسية من خادم Huawei.
- إزالة `UTF-8 BOM` (`\uFEFF`) و`\u0000` والمسافات من `/asp/GetRandCount.asp`.
- دعم **6 استراتيجيات مصادقة**: `Cookie-Auth` و `Form-Auth` عبر `POST`/`GET` و `HTTPS` التلقائي (مع قصر قبول الشهادة الذاتية على عنوان IP المحلي/الخاص فقط).
- قراءة متعددة لأسطر `Set-Cookie` والتحقق الفعلي من الجلسة على `/index.asp` و`/html/ssmp/deviceinfo/deviceinfo.asp`.
- تحليل كامل جسم صفحة HTML لاستخراج السبب الحقيقي (`LoginTimes`, `LockLeftTime`, `errcode`, `alert`, `window.location`) مع إيقاف المحاولات فوراً عند القفل المؤقت أو خطأ البيانات.

## الشاشات
- تسجيل الدخول المباشر + وضع تجريبي يحاكي خط **Idoom Fibre 300 Mbps**
- لوحة التحكم (إشارة الألياف `RX/TX`، الحرارة، الجهد، معلومات الجهاز)
- الأجهزة المتصلة (تصفية وحظر/سماح)
- إعدادات واي فاي 6 (`2.4 GHz` و `5 GHz`)
- مشاركة الواي فاي عبر رمز **QR**
- الجدولة والتحكم الأبوي
- التشخيص وسجل اتصال HTTP (قابل للنسخ)
