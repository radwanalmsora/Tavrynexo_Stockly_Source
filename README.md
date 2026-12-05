# Tavrynexo Stockly — نظام إدارة المخازن والمستودعات

برنامج سطح مكتب (Windows) بـ Flutter، يعمل بدون إنترنت، وقاعدة بياناته SQLite محلية.

## الأقسام
لوحة التحكم، المنتجات، المخازن، حركة المخزون (استلام/صرف/تحويل)، العملاء والموردون، الديون، الصندوق.

## استخراج ملف EXE عبر GitHub Actions
1. أنشئ مستودعاً جديداً على GitHub وارفع **محتويات** هذا المجلد (وليس المجلد نفسه).
2. افتح تبويب **Actions** ← **Build Windows EXE** ← **Run workflow** (أو يعمل تلقائياً عند أي push).
3. بعد انتهاء البناء نزّل الـ Artifact باسم `Tavrynexo_Stockly_Windows`:
   - `Tavrynexo_Stockly_Setup.exe` : ملف تثبيت واحد.
   - `Tavrynexo_Stockly_Portable.zip` : نسخة محمولة (شغّل `tavrynexo_stockly.exe`).

مكان قاعدة البيانات: `%APPDATA%` ← مجلد التطبيق ← `stockly.db` (انسخه للنسخ الاحتياطي).
