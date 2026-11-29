# KHADAMAT — تحديث واجهة البداية / الدخول / الجلسة

هذا تحديث لملفات Flutter الحالية **وليس مشروعًا جديدًا**. لا يحذف Backend أو Database أو شاشة `home_screen.dart` المخصصة للتطوير.

## 1. نسخة احتياطية (PowerShell)

شغّل من `C:\Projects\KHADAMAT\mobile`:

```powershell
Copy-Item .\lib ..\mobile_lib_backup_before_ui -Recurse
Copy-Item .\test\widget_test.dart ..\mobile_widget_test_before_ui.dart
```

## 2. فك الحزمة ونسخ الملفات

إذا حفظت ملف ZIP في Downloads: (الأمر يستبدل الملفات ذات المسارات نفسها بعد أخذ النسخة الاحتياطية)

```powershell
Expand-Archive -Path "$HOME\Downloads\KHADAMAT_UI_REVISION.zip" -DestinationPath "C:\Projects\KHADAMAT\mobile" -Force
```

انسخ الملفات بالمسارات الموجودة داخل الحزمة. لا تنسخ ملف الشعار من مكان آخر، بل أبقِ شعارك الأصلي في `assets/images/khadamat_logo.png`.

## 3. هيكل الملفات

- `lib/app/khadamat_app.dart` (يُستبدل)
- `lib/features/welcome/presentation/welcome_screen.dart` (يُستبدل)
- `lib/features/auth/presentation/login_screen.dart` (يُستبدل)
- `lib/features/auth/presentation/register_screen.dart` (جديد)
- `lib/features/auth/data/auth_service.dart` (يُستبدل)
- `lib/features/startup/presentation/app_entry_screen.dart` (جديد)
- `lib/features/account/presentation/account_screen.dart` (جديد)
- `test/widget_test.dart` (يُستبدل)

## 4. ما يحدث عند فتح التطبيق

- أول تشغيل، ولا توجد جلسة: شاشة البداية.
- بعد الضغط «ابدأ الآن»: تسجيل الدخول.
- عند الدخول الناجح: حفظ JWT بأمان، حفظ إكمال الترحيب، عرض حساب المستخدم.
- عند التشغيل التالي: التحقق من Access Token، وتجديده باستخدام Refresh Token إذا لزم، ثم الانتقال للحساب مباشرة.
- إن كانت الرموز منتهية/مسحوبة: الدخول مباشرة، دون الترحيب.
- عند تعذر الاتصال أثناء استعادة جلسة موجودة: عرض «إعادة المحاولة»، وعدم فرض الخروج.
- عند تسجيل الخروج: مسح الرموز المحلية ومحاولة إبطال Refresh Token على الخادم، وعرض الدخول دون الترحيب.

## 5. تنبيه مهم عن Backend

مسارات الدخول والتحقق والتحديث والخروج المستخدمة هي:

```
POST /api/accounts/token/
GET  /api/accounts/me/
POST /api/accounts/token/refresh/
POST /api/accounts/logout/
```

وفقًا للمحادثة، `token` و`me` مستخدمتان في التطبيق الحالي؛ **يجب التحقق** من مساري `token/refresh` و`logout` داخل مشروع Django الفعلي قبل اعتماد الاختبار الشامل.

لتسجيل حساب، تفترض الحزمة مؤقتًا وجود:

```
POST /api/accounts/register/
body: {"email": "...", "password": "...", "password_confirm": "..."}
```

لم يتوفر لدينا `RegisterSerializer` و`accounts/urls.py` الحاليان، لذلك **لا نضمن صحة حقول التسجيل**. إذا عرض الخادم 400 بعد تعبئة النموذج، افحص الحقول المطلوبة وتأكد من وجود خدمة إرسال رسالة تأكيد البريد. لا تستخدم بريدًا أو كلمة مرور حقيقية على HTTP المحلي.

الانتقال إلى الحساب بعد التسجيل يخضع لتأكيد البريد أولًا، وليس بمجرد إرسال نموذج التسجيل.

**شاشة الحساب الآن تعرض بيانات الجلسة فقط**، وليست لوحة الخدمات النهائية؛ ستُستبدل بلوحة العميل لاحقًا.

## 6. الفحص والتشغيل

```powershell
flutter pub get
dart format lib/app lib/features/welcome lib/features/startup lib/features/auth lib/features/account test/widget_test.dart
flutter analyze
flutter test
flutter run -d emulator-5554 -t lib/main.dart
```

وجود `flutter_secure_storage` و`http` ضمن `pubspec.yaml` مطلوب. تأكد أيضًا من تسجيل `assets/images/khadamat_logo.png` في قسم `flutter: assets:`.

لم يتم تشغيل Flutter Analyzer في بيئة توليد الحزمة؛ نتائج فحص جهازك هي المرجع.
