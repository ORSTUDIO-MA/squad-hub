# Squad Hub — النسخة الأولى

> الكود ما تجربش ولا تكومبيلاش. ممكن يبانو أخطاء فأول تشغيل.

## التشغيل (خاصك حاسوب)

1. ثبت Flutter وNode.js.
2. صاوب المشروع:

       flutter create squad_hub
       cd squad_hub
       flutter pub add firebase_core firebase_auth cloud_firestore

3. بدل المجلد `lib` بالمجلد `lib` اللي فهاد الملف.
4. فـ https://console.firebase.google.com صاوب مشروع، وفعل:
   - Authentication: Google و Email/Password
   - Firestore Database (production mode)
5. ربط التطبيق (كيصايب `lib/firebase_options.dart`):

       npm install -g firebase-tools
       firebase login
       dart pub global activate flutterfire_cli
       flutterfire configure

6. حط محتوى `firestore.rules` فـ Firestore > Rules ودير Publish.
7. للدخول بجوجل فـ Android: زيد SHA-1 و SHA-256 فإعدادات المشروع
   (`cd android && ./gradlew signingReport`)، ومن بعد عاود `flutterfire configure`.
8. شغل: `flutter run`

## نسخة الويب
كتبنى بوحدها مع كل push. فعل Settings > Pages > Source: GitHub Actions.
زيد `orstudio-ma.github.io` فـ Firebase > Authentication > Authorized domains.

## شنو كاين
- الدخول بجوجل والإيميل، والبروفايل الإجباري
- فتح سكواد، طلب انضمام، قبول ورفض وطرد، وسجل الدخول والخروج
- إعلانات بفلترة الرول والمستوى، وكتسالي من بعد 7 أيام
- لوحة خطط مباشرة: رسم، أيقونات، ممحاة، رجوع، قفل، 3 خطط محفوظة
- بلاغ وحظر للإعلانات

## شنو ما زال
- تأكيد الـ ID، تصويرة البروفايل وشعار السكواد
- الدعوة بالـ ID، ونائب القائد
- خرائط اللعبة (دابا كاينة شبكة فقط)، ومشاركة الخطة كتصويرة
- الدردشة، الصوت، الإشعارات، Premium، لوحة الإدارة
- فلترة البلد واللغة

## قبل النشر
- زيد زر مسح الحساب وسياسة الخصوصية (Google Play كيطلبهم).
- حد الخطط (3) كيتراقب غير فالتطبيق، ماشي فالسيرفر.

## تبديل اللعبة أو السمية
`lib/data.dart`: `appName` و `gameName`.
