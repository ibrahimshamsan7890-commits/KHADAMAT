# KHADAMAT | خدمات

مشروع تخرج لتطبيق خدمات يتيح للعميل تصفح قطاعات الخدمات والخدمات المتاحة، مع نظام حسابات ومصادقة. المستودع مخصص للعمل المشترك الخاص بين أعضاء الفريق.

## التقنيات

- Mobile: Flutter / Dart، Android emulator.
- Backend: Python 3.13.0، Django 5.2.19، Django REST Framework 3.18.3، Simple JWT 5.5.1.
- Database: PostgreSQL عبر Docker Compose.
- Authentication: Google Sign-In، بالإضافة إلى نظام المصادقة المحلي. Apple Sign-In مؤجل.
- بيئة التطوير الحالية: Windows وPowerShell وVS Code.

## بنية المشروع

```text
KHADAMAT/
  backend/
    accounts/
    catalog/
    config/
    manage.py
    requirements.txt
  mobile/
    android/
    ios/
    assets/
    lib/
    test/
    pubspec.yaml
    pubspec.lock
  compose.yaml
  .gitignore
  .env.example
  README.md
  SETUP.md
  CONTRIBUTING.md
  PROJECT_STATUS.md
```

- [دليل التجهيز والتشغيل والإيقاف](SETUP.md)
- [قواعد التعاون](CONTRIBUTING.md)
- [حالة المشروع](PROJECT_STATUS.md)

لا تُرفع ملفات `.env` الحقيقية، أو قواعد البيانات المحلية، أو النسخ الاحتياطية، أو بيئات التشغيل المؤقتة إلى Git. بيانات PostgreSQL المحلية ليست جزءًا من نسخة الكود. لا تُشارك بيانات المستخدمين أو مفاتيح الحسابات. هذه نسخة تطوير وليست إصدارًا إنتاجيًا.
