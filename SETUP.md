# KHADAMAT — دليل التجهيز والتشغيل والإيقاف

التعليمات موجهة إلى Windows وPowerShell. المسار المستخدم حاليًا `C:\Projects\KHADAMAT`. المستودع لم يُرفع بعد عند إعداد هذا الملف؛ استبدل OWNER باسم المالك بعد إنشائه وقبول الدعوة.

## 1. الأدوات المطلوبة

Git، Python 3.13 (النسخة الحالية 3.13.0)، Docker Desktop مع Compose، Flutter SDK، Android Studio وAndroid SDK ومحاكي Android، وVS Code اختياريًا. نسخة Flutter وAndroid SDK وPostgreSQL الفعلية لم تُثبت هنا؛ راجع `flutter --version` و`flutter doctor -v` على الجهاز الأصلي، وإعداد الصورة في `compose.yaml` قبل تثبيت نسخ مختلفة.

```powershell
git --version
py -3.13 --version
docker --version
docker compose version
flutter --version
flutter doctor -v
```

## 2. تنزيل الكود (مرة واحدة بعد إتاحة المستودع)

```powershell
New-Item -ItemType Directory -Path C:\Projects -Force | Out-Null
Set-Location C:\Projects
git clone https://github.com/OWNER/KHADAMAT.git
Set-Location KHADAMAT
```

لا تستخدم clone فوق مجلد المشروع الأصلي الموجود مسبقًا.

## 3. تجهيز متغيرات البيئة (مرة واحدة)

من جذر المشروع الجديد فقط:

```powershell
if (-not (Test-Path .env)) { Copy-Item .env.example .env }
notepad .env
```

استبدل القيم الوهمية في `.env` بقيم محلية. اسما قاعدة البيانات والمستخدم في النموذج مقترحان وليسا نسخًا من إعدادات الجهاز الأصلي. يجب مطابقتهما مع كيفية قراءة `compose.yaml` و`backend/config/settings.py`. اختر كلمة مرور فريدة ومفتاح Django جديدًا. يمكن توليد كل قيمة عشوائية محليًا باستخدام الأمر التالي مرتين (لا تشارك الناتج):

```powershell
py -3.13 -c "import secrets; print(secrets.token_urlsafe(48))"
```

اضبط `GOOGLE_OAUTH_CLIENT_ID` على Web Client ID الصحيح لمشروع OAuth المصرح لك باستخدامه. لا تستخدم OAuth client secret لهذا الحقل. لا تنسخ ملف `.env` الأصلي أو قيمه السرية إلى Git. الجهاز الأصلي الذي يعمل حاليًا لا يحتاج إلى استبدال `.env` أو تغيير كلمات المرور. تغيير إعدادات قاعدة بيانات سبق تهيئتها في Docker لا يغير بيانات اعتمادها تلقائيًا.

## 4. إعداد Backend (مرة واحدة)

```powershell
cd C:\Projects\KHADAMAT\backend
py -3.13 -m venv .venv
& .\.venv\Scripts\python.exe -m pip install -r requirements.txt
& .\.venv\Scripts\python.exe -m pip check
```

نفّذ إنشاء البيئة فقط إن لم تكن موجودة. ملف requirements يعكس قائمة المكتبات التي أبلغ عنها الجهاز الأصلي باستثناء pip نفسه. لم يُختبر تثبيتها في بيئة نظيفة بعد.

## 5. تشغيل PostgreSQL وتجهيز قاعدة البيانات

شغّل Docker Desktop وانتظر جاهزيته. من `backend`:

```powershell
docker compose --env-file ..\.env -f ..\compose.yaml up -d db
docker compose --env-file ..\.env -f ..\compose.yaml ps
& .\.venv\Scripts\python.exe manage.py check
& .\.venv\Scripts\python.exe manage.py migrate
```

`migrate` مطلوب على قاعدة جديدة وبعد مراجعة التغييرات عند إضافة migrations. لا تستخدم قاعدة إنتاجية. البيانات الموجودة على جهاز زميلك لا تنتقل بالـ clone؛ يلزم تجهيز بيانات الكتالوج التجريبية. اسم أمر إدخال بيانات الكتالوج لم يُتحقق منه. افحص:

```powershell
& .\.venv\Scripts\python.exe manage.py help
Get-ChildItem .\catalog -Recurse -File | Where-Object { $_.FullName -match '[\\/](commands|fixtures|migrations)[\\/]' } | Select-Object -ExpandProperty FullName
```

إذا لم تُنشئ migrations القطاعات والخدمات تلقائيًا، نفّذ فقط أمر التهيئة الموثق بعد تحديده مع الفريق. لا تستورد بيانات مستخدمين حقيقية. الهدف من الحالة السابقة: 4 قطاعات و11 خدمة.

## 6. تشغيل Django (نافذة PowerShell مستقلة)

```powershell
cd C:\Projects\KHADAMAT\backend
& .\.venv\Scripts\python.exe manage.py check
& .\.venv\Scripts\python.exe manage.py runserver 127.0.0.1:8000
```

اترك النافذة تعمل. هذا أمر التشغيل المحلي المستخدم سابقًا. إذا فشل اتصال محاكي Android، تحقق من عنوان API في Flutter (عادة `http://10.0.2.2:8000`) ومن إعدادات Django والشبكة قبل تعديل أي شيء. لم يتم تأكيد اسم خيار dart-define خاص بعنوان API.

## 7. تجهيز Flutter وتشغيل التطبيق (نافذة مستقلة)

شغّل Android emulator من Device Manager. ثم:

```powershell
cd C:\Projects\KHADAMAT\mobile
flutter pub get
flutter devices
$webClientId = Read-Host "Enter Google Web Client ID"
flutter run -d emulator-5554 -t lib/main.dart "--dart-define=GOOGLE_WEB_CLIENT_ID=$webClientId"
```

استبدل `emulator-5554` إذا اختلف معرّف الجهاز في نتيجة `flutter devices`. يجب تطابق Web Client ID مع قيمة `GOOGLE_OAUTH_CLIENT_ID` في Backend. قد يلزم تسجيل بصمة SHA-1 لمفتاح Android debug الخاص بجهاز الزميل ضمن OAuth Android client للمشروع وباسم حزمة التطبيق الصحيح. لتحديد البصمة:

```powershell
cd C:\Projects\KHADAMAT\mobile\android
.\gradlew.bat signingReport
```

تتم إدارة OAuth بواسطة مالك مشروع Google المصرح له؛ لا تنقل مفاتيح التوقيع الخاصة بين الأجهزة. Apple Sign-In مؤجل.

## 8. الإيقاف الآمن

1. نافذة Flutter: اضغط `q` أو `Ctrl+C`.
2. نافذة Django: اضغط `Ctrl+C`.
3. أوقف المحاكي عند الحاجة.
4. أوقف قاعدة البيانات دون حذفها:

```powershell
cd C:\Projects\KHADAMAT\backend
docker compose --env-file ..\.env -f ..\compose.yaml stop db
```

5. أغلق Docker Desktop عند الحاجة بعد التأكد من عدم وجود مشاريع أخرى تستخدمه.

لا تستخدم `docker compose down -v` لأن ذلك قد يحذف بيانات volumes. لا يلزم إعادة تثبيت الحزم أو إنشاء `.env` عند كل تشغيل.

## 9. اختبار جهاز جديد

- نجاح `pip check` و`manage.py check` و`migrate`.
- نجاح اتصال Django بقاعدة البيانات، وعرض الكتالوج التجريبي الصحيح.
- نجاح `flutter pub get` و`flutter analyze` و`flutter test`؛ سجّل أي فشل دون تجاهله.
- فتح التطبيق، وتجربة التسجيل والدخول المحلي وGoogle والحساب والخروج بحسب الوظائف المتاحة.
- التحقق من واجهة العميل والقطاعات والخدمات.

لا يعد التجهيز ناجحًا قبل التجربة الفعلية على جهاز الزميل.
