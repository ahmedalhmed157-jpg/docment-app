import 'package:flutter/widgets.dart';

/// Lightweight two-language string table used by the redesigned screens.
/// Keeping it local avoids adding a full localisation package to the demo.
class AppStrings {
  final bool isArabic;

  const AppStrings(this.isArabic);

  String _t(String ar, String en) => isArabic ? ar : en;

  String get appName => 'DocumentApp';
  String get tagline => _t('امسح. استخرج. نظّم.', 'Scan. Extract. Organize.');
  String get madeBy => _t('Made by Ahmed', 'Made by Ahmed');

  String get home => _t('الرئيسية', 'Home');
  String get library => _t('المكتبة', 'Library');
  String get scan => _t('الماسح', 'Scan');
  String get history => _t('السجل', 'History');
  String get account => _t('الحساب', 'Account');

  String greeting(String name) => _t('مرحباً، $name', 'Welcome, $name');
  String get welcomeNameTitle =>
      _t('أهلاً بك! ما اسمك؟', 'Welcome! What should we call you?');
  String get welcomeNameSubtitle => _t(
    'سنستخدم اسمك في الترحيب وعنوان المكتبة، ويمكنك تغييره لاحقاً من الحساب.',
    'We use your name for greetings and the Library title. You can change it later from Account.',
  );
  String get nameRequired =>
      _t('اكتب اسمك للمتابعة', 'Enter your name to continue');
  String get continueLabel => _t('متابعة', 'Continue');
  String get homeSubtitle => _t(
    'كل مستنداتك ونصوصك بمكان واحد',
    'All your documents and text in one place',
  );
  String get quickActions => _t('إجراءات سريعة', 'Quick actions');
  String get scanWithCamera => _t('مسح بالكاميرا', 'Camera scan');
  String get importImage => _t('استيراد صورة', 'Import image');
  String get myDocuments => _t('مستنداتي', 'My documents');
  String get openDocument => _t('فتح مستند', 'Open document');
  String get documentReader => _t('قارئ المستندات', 'Document reader');
  String get viewAll => _t('عرض الكل', 'View all');
  String get noRecentOcr => _t(
    'ماكو نصوص OCR لحد الآن. ابدأ بمسح صورة.',
    'No OCR text yet. Scan an image to start.',
  );
  String get resultTitle => _t('نتيجة OCR', 'OCR result');
  String get extractedText => _t('النص المستخرج', 'Extracted text');
  String get changesSaved => _t('تم حفظ التعديلات', 'Changes saved');
  String get exportTxt => _t('نص TXT', 'TXT');
  String get exportDoc => _t('ملف DOC', 'DOC');
  String get exportSuccess =>
      _t('تم تنزيل الملف بنجاح', 'File downloaded successfully');
  String get exportFailed => _t(
    'تعذر حفظ الملف. جرّب مرة ثانية.',
    'Could not save the file. Try again.',
  );
  String get clearResult => _t('مسح النتيجة', 'Clear result');

  String get scanTitle => _t('عندك صورة مو واضحة؟', 'Have an unclear photo?');
  String get scanSubtitle => _t(
    'بسيطة، استعمل الماسح الضوئي حتى تقصّ الصورة وتعدّل وضوحها.',
    'Use the document scanner to crop and enhance it.',
  );
  String get capture => _t('التقط', 'Capture');
  String get importFromGallery => _t('استورد من المعرض', 'Import from gallery');
  String get cameraScanner => _t('كاميرا السكان', 'Scanner camera');
  String get galleryScanner => _t('سكان من المعرض', 'Scan from gallery');
  String get recentScans => _t('آخر عمليات السكان', 'Recent scans');
  String get noRecentScans => _t(
    'ماكو مستندات ممسوحة بعد. ابدأ من الأعلى.',
    'No scanned documents yet. Start above.',
  );
  String get ocrRunning => _t('جارٍ استخراج النص...', 'Extracting text...');

  String get scanAction => _t('امسح مستندًا', 'Scan a document');
  String get scanActionHint => _t(
    'ماسح المستندات للقص والتحسين. استخدم ماسح الوصولات للحساب، أو OCR للنص فقط.',
    'Document scanner for crop/enhance. Use receipt scanner for totals, or OCR for text only.',
  );
  String get scanWebUnavailable => _t(
    'ماسح المستندات متاح في التطبيق فقط. يمكنك استخدام استخراج النص OCR على الويب.',
    'Document scanning is available in the app only. OCR text extraction is available on the web.',
  );
  String get chooseScanSource =>
      _t('كيف تريد المسح؟', 'How would you like to scan?');
  String get scanSectionTitle =>
      _t('الماسح الضوئي · قص وتحسين', 'Document scanner · crop & enhance');
  String get ocrSectionTitle => _t('استخراج نص OCR', 'Extract text (OCR)');
  String get receiptScannerAction => _t('ماسح الوصولات', 'Receipt scanner');
  String get receiptScannerHint => _t(
    'استخراج نص + حساب المجموع والأصناف',
    'Extract text + totals and items',
  );
  String get ocrTextOnlyHint => _t(
    'استخراج النص فقط بدون قائمة حساب',
    'Extract text only, no totals list',
  );
  String get receiptScannerSectionTitle =>
      _t('ماسح الوصولات · OCR + حساب', 'Receipt scanner · OCR + totals');
  String get sourceReceiptCamera =>
      _t('كاميرا الوصول · استخراج + حساب', 'Receipt camera · extract + totals');
  String get sourceReceiptGallery =>
      _t('معرض الوصول · استخراج + حساب', 'Receipt gallery · extract + totals');
  String get sourceScannerCamera =>
      _t('كاميرا المستندات · قص وتحسين', 'Document camera · crop & enhance');
  String get sourceScannerGallery =>
      _t('معرض الصور · قص وتحسين', 'Photo library · crop & enhance');
  String get sourceOcrCamera =>
      _t('كاميرا لاستخراج النص', 'Camera · extract text');
  String get sourceOcrGallery =>
      _t('معرض لاستخراج النص', 'Photo library · extract text');
  String get documentFilters => _t('فلاتر الصورة', 'Image filters');
  String get filterCurrentPage =>
      _t('فلتر الصفحة الحالية', 'Current page filter');
  String get filterApplied => _t('تم تطبيق الفلتر', 'Filter applied');
  String get filterFailed =>
      _t('تعذّر تطبيق الفلتر', 'Could not apply the filter');
  String get filterOriginal => _t('الأصلية', 'Original');
  String get filterOriginalHint => _t('بدون تغيير', 'No changes');
  String get filterGrayscale => _t('رمادي', 'Grayscale');
  String get filterGrayscaleHint => _t('درجات رمادية', 'Gray tones');
  String get filterBlackWhite => _t('أبيض وأسود', 'Black & white');
  String get filterBlackWhiteHint =>
      _t('نص أوضح للطباعة', 'Crisper print text');
  String get filterHighContrast => _t('تباين عالٍ', 'High contrast');
  String get filterHighContrastHint =>
      _t('يمنع الخلفية الباهتة', 'Reduces washed-out backgrounds');
  String get filterSharpen => _t('حدة', 'Sharpen');
  String get filterSharpenHint =>
      _t('يبرز حروف النص', 'Makes text edges clearer');
  String scannedDocumentTitle(String stamp) =>
      _t('مستند ممسوح $stamp', 'Scanned document $stamp');
  String ocrPageFailure(int page) => _t(
    'تعذر استخراج النص من الصفحة $page.',
    'Could not extract text from page $page.',
  );
  String get retrySameImage =>
      _t('إعادة المحاولة على نفس الصورة', 'Retry the same image');
  String get ocrRateLimit => _t(
    'تجاوزت خدمة OCR الحد المسموح. انتظر قليلاً ثم أعد المحاولة.',
    'The OCR quota or rate limit was reached. Wait a moment and try again.',
  );
  String get ocrConfigFailed => _t(
    'إعداد خدمة OCR غير صالح. راجع مفتاح Gemini ثم أعد المحاولة.',
    'The OCR configuration is invalid. Check the Gemini key and try again.',
  );

  String historyTitle(String name) =>
      _t('هل فقدت شيئاً يا $name؟!', 'Lost something, $name?');
  String get historySubtitle => _t(
    'أي ملف أو مستند أو صورة تعدّل عليها تنحفظ هنا، سواء كان OCR أو SCAN.',
    'Every file, document, or image you modify is saved here, whether OCR or SCAN.',
  );
  String get filterAll => _t('الكل', 'All');
  String get filterOcr => _t('OCR', 'OCR');
  String get filterScan => _t('SCAN', 'SCAN');
  String get noDocuments =>
      _t('ماكو مستندات محفوظة لحد الآن.', 'No saved documents yet.');
  String get noDocumentsHint => _t(
    'امسح مستنداً أو استخرج نصاً حتى يظهر هنا.',
    'Scan a document or extract text to see it here.',
  );
  String get latestDocument =>
      _t('آخر مستند تم تعديله', 'Last edited document');
  String get allDocuments => _t('كل المستندات', 'All documents');
  String get pages => _t('صفحة', 'pages');
  String get page => _t('صفحة', 'page');
  String get scanSource => _t('سكان', 'SCAN');
  String get ocrSource => _t('نص OCR', 'OCR');

  String libraryTitle(String name) =>
      _t('التزم الصمت يا $name!', 'Quiet please, $name!');
  String get librarySubtitle => _t(
    'أنت في المكتبة الآن. كل شيء مرتب بمكانه.',
    'You are in the library now. Everything in its place.',
  );
  String get saved => _t('المحفوظات', 'Saved');
  String get savedHint => _t('كل المستندات والنصوص', 'All documents and text');
  String get saveFile => _t('حفظ الملف', 'Save file');
  String get saveFileHint => _t(
    'احفظ الملف ليظهر في المحفوظات، وإلا سيبقى في السجل.',
    'Save the file to add it to Saved; otherwise it stays in History.',
  );
  String get savedToLibrary =>
      _t('تم حفظ الملف في المحفوظات', 'File saved to Saved');
  String get removeFromSaved => _t('إزالة من المحفوظات', 'Remove from Saved');
  String get removedFromSaved =>
      _t('تمت إزالة الملف من المحفوظات', 'File removed from Saved');
  String get saveFailed =>
      _t('تعذر حفظ الملف. حاول مرة أخرى.', 'Could not save the file.');
  String get historyOnly => _t('في السجل فقط', 'History only');
  String get trash => _t('المهملات', 'Trash');
  String get trashHint =>
      _t('استرجع أو احذف نهائياً', 'Restore or delete permanently');
  String get downloads => _t('التنزيلات', 'Downloads');
  String get downloadsHint => _t('الملفات اللي نزلتها', 'Files you downloaded');
  String get readerHint =>
      _t('PDF و Word و PowerPoint', 'PDF, Word & PowerPoint');
  String get cancel => _t('إلغاء', 'Cancel');
  String get create => _t('إنشاء', 'Create');
  String get delete => _t('حذف', 'Delete');
  String get restore => _t('استرجاع', 'Restore');
  String get deletePermanently => _t('حذف نهائي', 'Delete permanently');
  String get deletePermanentlyConfirm => _t(
    'سيُحذف نهائياً ولا يمكن استرجاعه.',
    'It will be permanently deleted and cannot be restored.',
  );
  String get restoreSuccess => _t('تم استرجاع المستند', 'Document restored');
  String get deleteSuccess =>
      _t('تم نقل المستند إلى المهملات', 'Document moved to Trash');
  String get deletePermanentlySuccess =>
      _t('تم الحذف نهائياً', 'Permanently deleted');
  String get moveToTrash => _t('نقل إلى المهملات', 'Move to Trash');
  String get noTrash => _t('المهملات فارغة.', 'Trash is empty.');
  String get emptyTrash => _t('تفريغ المهملات', 'Empty trash');
  String get noDownloads => _t('ماكو ملفات منزلة بعد.', 'No downloads yet.');
  String get downloadDeleted =>
      _t('تم نقل الملف إلى سلة المحذوفات', 'File moved to Trash');
  String get restoreFileSuccess => _t('تم استرجاع الملف', 'File restored');
  String get fileTrashConfirm => _t(
    'سيُنقل الملف إلى سلة المحذوفات ويمكن استرجاعه لاحقاً.',
    'The file will move to Trash and can be restored later.',
  );
  String get trashedFiles => _t('ملفات محذوفة', 'Deleted files');
  String get open => _t('فتح', 'Open');

  String get accountTitle => _t('الحساب', 'Account');
  String get accountSection => _t('الحساب', 'Account');
  String get accountSubtitle =>
      _t('ملفك الشخصي ومعلوماتك', 'Your profile and info');
  String get settingsTitle => _t('الإعدادات', 'Settings');
  String get settingsSubtitle =>
      _t('اللغة والمظهر والتطبيق', 'Language, appearance, and app');
  String get settingsMovedHint => _t(
    'اللغة والمظهر والتحديثات موجودة في صفحة الإعدادات (زر الترس في الأعلى).',
    'Language, theme, and updates are in Settings (the gear in the top bar).',
  );
  String get editName => _t('تعديل الاسم', 'Edit name');
  String get displayName => _t('الاسم الظاهر', 'Display name');
  String get language => _t('اللغة', 'Language');
  String get arabic => _t('عربي', 'Arabic');
  String get english => _t('إنكليزي', 'English');
  String get theme => _t('المظهر', 'Theme');
  String get light => _t('فاتح', 'Light');
  String get dark => _t('داكن', 'Dark');
  String get about => _t('حول التطبيق', 'About');
  String get contact => _t('تواصل معنا', 'Contact');
  String get changePhoto => _t('تغيير الصورة', 'Change photo');
  String get fromGallery => _t('من المعرض', 'From gallery');
  String get fromCamera => _t('التقط صورة', 'Take a photo');
  String get removePhoto => _t('حذف الصورة', 'Remove photo');
  String get version => _t('الإصدار', 'Version');
  String get downloadApp => _t('تحميل التطبيق', 'Download app');
  String get downloadAppHint =>
      _t('تحميل ملف APK من الموقع', 'Download APK from the website');
  String get checkUpdates => _t('التحقق من التحديثات', 'Check for updates');
  String get checkingUpdates =>
      _t('جارٍ التحقق من التحديثات...', 'Checking for updates...');
  String get updateAvailable => _t('يتوفر تحديث جديد', 'Update available');
  String updateAvailableBody(String latest, String current) => _t(
    'الإصدار الجديد $latest متاح (الإصدار الحالي $current).',
    'Version $latest is available (current: $current).',
  );
  String get updateNow => _t('تحديث', 'Update');
  String get upToDate => _t('التطبيق محدّث', 'App is up to date');
  String get updateCheckFailed =>
      _t('تعذر التحقق من التحديثات', 'Could not check for updates');
  String get openDownloadPage => _t('فتح صفحة التحميل', 'Open download page');
  String get later => _t('لاحقاً', 'Later');
  String get scanResultReadyNotification => _t(
    'اكتمل استخراج النص والنتيجة جاهزة.',
    'Text extraction finished and the result is ready.',
  );
  String get updateDownloadingNotification =>
      _t('جارٍ تنزيل تحديث التطبيق...', 'Downloading app update...');
  String get updateDownloadedNotification => _t(
    'اكتمل تنزيل التحديث وجاهز للتثبيت.',
    'Update downloaded and ready to install.',
  );
  String get installUnknownApps => _t(
    'السماح بالتثبيت من مصادر غير معروفة',
    'Allow install from unknown sources',
  );
  String get installUnknownAppsHint => _t(
    'فعّل هذا الخيار إذا فشل تثبيت التحديث أو خرج التطبيق تلقائياً.',
    'Enable this if update install fails or the app closes automatically.',
  );
  String get openInstallSettings =>
      _t('فتح إعدادات التثبيت', 'Open install settings');
  String get webUpdatesHint => _t(
    'على الويب يتم التحديث تلقائياً بعد إعادة نشر الموقع. حدّث الصفحة إذا لزم.',
    'On web, updates arrive after redeploy. Refresh the page if needed.',
  );
  String get rights => _t('جميع الحقوق محفوظة', 'All rights reserved');
  String get aboutText => _t(
    'تطبيق DocumentApp يجمع السكان الضوئي واستخراج النص العربي والإنجليزي في مكان واحد، مع حفظ آمن للسجل والملفات.',
    'DocumentApp combines document scanning with Arabic and English OCR in one place, with a safe local history.',
  );
  String get contactHint =>
      _t('اضغط على أي حساب لنسخ المعرّف', 'Tap an account to copy its handle');
  String get copied => _t('تم نسخ المعرّف', 'Handle copied');

  String get lockFile => _t('قفل الملف', 'Lock file');
  String get unlockFile => _t('إزالة القفل', 'Unlock file');
  String get locked => _t('مقفل', 'Locked');
  String get confirmCode => _t('تأكيد رمز الأمان', 'Confirm security code');
  String get wrongCode =>
      _t('الرمز غلط. جرب مرة ثانية.', 'Wrong code. Try again.');
  String get codeMismatch =>
      _t('الرمزين ما متطابقين.', 'The codes do not match.');
  String get codeTooShort => _t(
    'الرمز لازم يكون 4 أرقام على الأقل.',
    'The code must be at least 4 digits.',
  );
  String get fileLocked => _t('تم قفل الملف', 'File locked');
  String get fileUnlocked => _t('تم إزالة القفل', 'File unlocked');

  String get searchHint => _t('ابحث في مستنداتك', 'Search your documents');
  String get noSearchResults =>
      _t('ماكو نتائج مطابقة.', 'No matching results.');
  String get extractOcr => _t('استخراج النص OCR', 'Extract OCR text');
  String get reExtractOcr => _t('إعادة استخراج النص', 'Re-extract text');
  String get extracting => _t('جارٍ استخراج النص...', 'Extracting text...');
  String get ocrNotConfigured => _t(
    'خدمة OCR غير مهيأة. مرّر --dart-define=GEMINI_PROXY_URL (موصى به) أو --dart-define=GEMINI_API_KEY عند البناء أو التشغيل.',
    'OCR is not configured. Pass --dart-define=GEMINI_PROXY_URL (recommended) or --dart-define=GEMINI_API_KEY when building or running.',
  );
  String get ocrReady => _t(
    'خدمة OCR جاهزة. اختر صورة واضحة وخلّينا نستخرج النص.',
    'OCR is ready. Pick a clear image and let us extract the text.',
  );
  String get extractTextTitle =>
      _t('استخرج النص من صورة', 'Extract text from an image');
  String get extractTextHint => _t(
    'صوّر المستند أو اختر صورة من المعرض، ونحن نقرأ النص العربي والإنجليزي.',
    'Capture a document or choose a gallery image; Arabic and English text will be read for you.',
  );
  String get scanEnhanceHint => _t(
    'إذا الصورة مائلة أو الإضاءة ضعيفة، استعمل الماسح الضوئي حتى تقصّها وتوضّحها.',
    'If the image is tilted or badly lit, use the document scanner to crop and enhance it.',
  );
  String get pageText => _t('نص الصفحة', 'Page text');
  String get noTextYet => _t(
    'ماكو نص مستخرج لهذه الصفحة بعد.',
    'No text extracted for this page yet.',
  );
  String get editPageText => _t('تعديل النص', 'Edit text');
  String get exportMenu => _t('تصدير', 'Export');
  String get exportImagesPdf => _t('PDF من الصور', 'PDF from images');
  String get exportTextPdf => _t('PDF من النص', 'PDF from text');
  String get copyText => _t('نسخ النص', 'Copy text');
  String get copiedText => _t('تم نسخ النص', 'Text copied');
  String get emptyTrashConfirm => _t(
    'راح تنحذف كل الملفات الموجودة بالمهملات نهائياً.',
    'Everything in Trash will be permanently deleted.',
  );
  String get deleteDocumentConfirm => _t(
    'راح ينتقل المستند إلى المهملات، وتكدر تسترجعه بعدين.',
    'The document will move to Trash and can be restored later.',
  );
  String get nameUpdated => _t('تم تحديث الاسم', 'Name updated');
  String get photoUpdated => _t('تم تحديث الصورة', 'Photo updated');
  String get imagePickFailed => _t(
    'تعذر فتح المعرض أو الكاميرا.',
    'Could not open the gallery or camera.',
  );
  String get telegram => _t('تيليجرام', 'Telegram');
  String get instagram => _t('إنستغرام', 'Instagram');
  String get openResult => _t('فتح النتيجة', 'Open result');
  String get resultSaved =>
      _t('النتيجة محفوظة بالسجل', 'Result saved to history');
  String get resultNotSaved => _t('النتيجة غير محفوظة', 'Result not saved');
  String get retrySave => _t('حفظ النتيجة', 'Save result');
  String get documentLocked => _t('الملف مقفل', 'File is locked');
  String get editLockedHint => _t(
    'أدخل رمز الأمان حتى تعدّل النص.',
    'Enter the security code to edit the text.',
  );
  String get securityCode => _t('رمز الأمان', 'Security code');
  String get showPassword => _t('إظهار الرمز', 'Show code');
  String get hidePassword => _t('إخفاء الرمز', 'Hide code');
  String get saveDocument => _t('حفظ المستند', 'Save document');
  String get source => _t('المصدر', 'Source');
  String get lastModified => _t('آخر تعديل', 'Last modified');
  String get documents => _t('مستند', 'documents');
  String get settings => _t('الإعدادات', 'Settings');
  String get tapToChange => _t('اضغط للتغيير', 'Tap to change');
  String get statsDocs => _t('المستندات', 'Documents');
  String get statsOcr => _t('نصوص OCR', 'OCR texts');
  String get statsScans => _t('عمليات السكان', 'Scans');
  String get fileMissing => _t('الملف غير موجود.', 'File not found.');
  String get openFailed => _t('تعذر فتح الملف.', 'Could not open the file.');
  String get openWithAnotherApp =>
      _t('فتحه بتطبيق آخر', 'Open with another app');
  String get viewerUnavailable => _t(
    'تعذر عرض هذا المستند داخل التطبيق.',
    'This document could not be displayed inside the app.',
  );
  String get openDocumentHint => _t(
    'افتح المستند باستخدام التطبيق المناسب المثبّت على جهازك.',
    'Open the document with a suitable app installed on your device.',
  );
  String get saveJpg => _t('حفظ JPG', 'Save JPG');
  String get savePng => _t('حفظ PNG', 'Save PNG');
  String get noImages => _t(
    'ماكو صور محفوظة بهذا المستند.',
    'No images are saved in this document.',
  );
  String get addCode => _t('أضف رمز أمان', 'Add a security code');
  String get lockConfirm => _t(
    'راح يحتاج رمز الأمان لعرض النص ونسخه وتصديره وتعديله.',
    'A security code will be required to view, copy, export and edit the text.',
  );
  String get exportEmptyText =>
      _t('ماكو نص حتى ينزل.', 'There is no text to export.');
  String get unlocked => _t('غير مقفل', 'Unlocked');
  String get pdfShort => _t('PDF', 'PDF');
  String get nothingHere => _t('ماكو شي لعرضه هنا.', 'Nothing to show here.');
  String get reExtractConfirm => _t(
    'إعادة استخراج النص راح تستبدل النص الحالي للصفحات.',
    'Re-extracting will replace the current page text.',
  );

  String get ok => _t('حسناً', 'OK');
  String get save => _t('حفظ', 'Save');
  String get close => _t('إغلاق', 'Close');
  String get loading => _t('جارٍ التحميل...', 'Loading...');
  String get error => _t('حدث خطأ', 'Something went wrong');
  String get loadFailed => _t(
    'تعذر تحميل البيانات. تأكد من مساحة التخزين ثم أعد المحاولة.',
    'Could not load your data. Check storage space and try again.',
  );
  String get retry => _t('إعادة المحاولة', 'Retry');
  String get offlineTitle => _t('بدون إنترنت', 'You are offline');
  String get offlineMessage => _t(
    'تعذر الاتصال بخدمة OCR. تحقق من الإنترنت ثم أعد المحاولة على نفس الصورة.',
    'The OCR service is unreachable. Check your connection and retry the same image.',
  );
  String get lockedContentTitle => _t('مستند مقفل', 'Locked document');
  String get lockedContentMessage => _t(
    'أدخل رمز الأمان لعرض النص ونسخه وتصديره.',
    'Enter the security code to view, copy, and export the text.',
  );
  String get unlockToView => _t('فتح القفل للعرض', 'Unlock to view');
  String get verifyCodeMessage =>
      _t('أدخل رمز الأمان للمتابعة.', 'Enter the security code to continue.');
  String get documentMenu => _t('خيارات المستند', 'Document options');
  String get settingsSaveFailed => _t(
    'تعذر حفظ الإعدادات. لم يتغير الإعداد.',
    'Could not save the setting. Nothing was changed.',
  );
  String get operationFailed => _t(
    'تعذر إكمال العملية. حاول مرة أخرى.',
    'Could not complete the operation. Try again.',
  );
  String get done => _t('تم', 'Done');
  String get all => _t('الكل', 'All');
  String get documentTitle => _t('المستند', 'Document');
  String get greetingFallback => _t('اسم المستخدم', 'User');

  String get financialTitle => _t('الملخص المالي', 'Financial summary');
  String get financialSubtitle =>
      _t('أصناف ومبالغ من الوصل', 'Items and amounts from the receipt');
  String get financialTotal => _t('الإجمالي', 'Total');
  String get financialSubtotal => _t('المجموع', 'Subtotal');
  String get financialTax => _t('الضريبة', 'Tax');
  String get financialDiscount => _t('الخصم', 'Discount');
  String get financialChange => _t('الباقي', 'Change');
  String get financialDetails => _t('تفاصيل الحساب', 'Calculation details');
  String get financialEntries => _t('البنود المكتشفة', 'Detected items');
  String get financialMatches =>
      _t('مطابق للمبلغ المكتوب', 'Matches the printed total');
  String get financialDiffers =>
      _t('يختلف عن المبلغ المكتوب', 'Differs from the printed total');
  String get financialDeclared => _t('المبلغ المكتوب', 'Printed total');
  String get financialComputed => _t('المبلغ المحسوب', 'Calculated total');
  String get financialHint => _t(
    'يُضرب العدد في سعر الوحدة ويُجمع الإجمالي محلياً، مع استبعاد بيانات الوصل.',
    'Quantity is multiplied by unit price and totals are summed locally, ignoring receipt metadata.',
  );
  String get financialCopy => _t('نسخ الإجمالي', 'Copy total');
  String get financialCopied => _t('تم نسخ الإجمالي', 'Total copied');
  String get financialItems => _t('بند', 'items');
  String get financialOperation => _t('العملية', 'Operation');

  // Smart Document Assistant -------------------------------------------------
  String get smartDashboardTitle => _t('المستندات الذكية', 'Smart documents');
  String get smartDashboardSubtitle =>
      _t('إدارة مستنداتك بطريقة أذكى', 'Manage your documents smarter');
  String get smartMoreTitle =>
      _t('المزيد من الميزات الذكية', 'More smart features');
  String get documentSummariesTitle =>
      _t('ملخصات المستندات', 'Document summaries');
  String get documentSummariesHint => _t(
    'ملخصات وتواريخ مهمة مستخرجة من مستنداتك المحفوظة.',
    'Summaries and important dates extracted from your saved documents.',
  );
  String get documentSummariesEmpty =>
      _t('لا توجد ملخصات محفوظة بعد', 'No saved summaries yet');
  String get duplicateCheckTitle =>
      _t('فحص الوصولات المكررة', 'Duplicate check');
  String get duplicateCheckHint => _t(
    'يجمع الوصولات المتطابقة محلياً حسب المتجر والتاريخ والمبلغ والأصناف.',
    'Groups matching receipts locally by store, date, amount and items.',
  );
  String get duplicateCheckEmpty => _t(
    'لا توجد وصولات مكررة بين المحفوظات',
    'No duplicates among saved receipts',
  );
  String get comparisonEmpty => _t(
    'لا توجد صور معدّلة يمكن مقارنتها بعد',
    'No processed images to compare yet',
  );
  String get totalPurchases =>
      _t('إجمالي المشتريات المسجلة', 'Recorded purchases');
  String get noCurrency => _t('بدون عملة محددة', 'No currency');
  String get quickReceipts => _t('دفتر الوصولات', 'Receipt ledger');
  String get quickSearch => _t('البحث الذكي', 'Smart search');
  String get quickAnalytics => _t('تحليل المشتريات', 'Purchase insights');
  String get quickReminders => _t('التذكيرات', 'Reminders');
  String get recentDocuments => _t('آخر المستندات', 'Recent documents');
  String receiptsCount(int count) => _t('$count وصل', '$count receipts');
  String remindersCount(int count) => _t('$count تذكير', '$count reminders');
  String get ledgerTitle => _t('دفتر الوصولات', 'Receipt ledger');
  String get ledgerSubtitle => _t(
    'مشترياتك وأسعارك في مكان واحد',
    'Your purchases and prices in one place',
  );
  String get ledgerEmpty =>
      _t('لم يتم العثور على وصولات بعد', 'No receipts found yet');
  String get ledgerEmptyHint => _t(
    'امسح وصلاً ليظهر هنا مع أصنافه وإجماليه',
    'Scan a receipt to see its items and total here',
  );
  String get storeLabel => _t('المتجر', 'Store');
  String get purchaseDateLabel => _t('تاريخ الشراء', 'Purchase date');
  String get unitPriceLabel => _t('سعر الوحدة', 'Unit price');
  String get lineTotalLabel => _t('مجموع الصنف', 'Line total');
  String get itemsCount => _t('أصناف', 'items');
  String get priceHistoryTitle => _t('تاريخ السعر', 'Price history');
  String get priceUp => _t('ارتفاع', 'Increase');
  String get priceDown => _t('انخفاض', 'Decrease');
  String get priceNoHistory => _t(
    'يحتاج المقارنة إلى وصلين على الأقل',
    'At least two receipts are needed to compare a price',
  );
  String get previousPriceLabel => _t('السعر السابق', 'Previous price');
  String get currentPriceLabel => _t('السعر الحالي', 'Current price');
  String get pricePercent => _t('نسبة التغير', 'Change');
  String get summaryTitle => _t('ملخص المستند', 'Document summary');
  String get reviewNeeded => _t('مراجعة مطلوبة', 'Review needed');
  String get uncertainFieldsTitle => _t('حقول غير مؤكدة', 'Uncertain fields');
  String get uncertainFieldsHint => _t(
    'لم يقرأ النموذج هذه الحقول بثقة، راجعها قبل الاعتماد عليها.',
    'The model was not confident about these fields. Review them before relying on them.',
  );
  String get noUncertainFields => _t(
    'لا توجد حقول معلّمة بعد المراجعة',
    'No fields were flagged for review',
  );
  String get confidenceNote => _t(
    'مؤشر المراجعة يعني حقولاً غير مؤكدة، وليس نسبة دقة فعلية.',
    'The review flag marks uncertain fields, not a real accuracy score.',
  );
  String get reminderTitle => _t('التذكيرات', 'Reminders');
  String get reminderEmpty =>
      _t('لا توجد تذكيرات قريبة', 'No upcoming reminders');
  String get reminderHint => _t(
    'تُستخرج التواريخ المهمة من المستندات، ويمكن إضافة تذكير يدوي.',
    'Important dates are extracted from documents; you can also add your own.',
  );
  String get addReminder => _t('إضافة تذكير', 'Add reminder');
  String get markDone => _t('تم التنفيذ', 'Mark done');
  String get restoreReminder => _t('إعادة التذكير', 'Restore');
  String get overdueLabel => _t('متأخر', 'Overdue');
  String get dueSoonLabel => _t('خلال أيام', 'Due soon');
  String get reminderTitleInput => _t('عنوان التذكير', 'Reminder title');
  String get reminderDateInput => _t('التاريخ', 'Date');
  String get reminderInAppOnly => _t(
    'قد يصلك إشعار عند حلول موعد التذكير على الهاتف (إذا كانت الإشعارات '
        'مفعّلة)، ويبقى بإمكانك مراجعة كل التذكيرات من هذه القائمة في أي وقت.',
    'On the phone, a reminder can send a notification when it\u2019s due '
        '(if notifications are allowed); you can always check the full list '
        'here too.',
  );

  String get budgetTitle => _t('الميزانية الشهرية', 'Monthly budget');
  String get budgetSubtitlePrompt => _t(
    'حدد سقف إنفاق شهري عشان التطبيق ينبهك قبل لا تتجاوزه',
    'Set a monthly spending limit so the app can warn you before you go over',
  );
  String budgetDaysLeft(int days) =>
      _t('$days يوم متبقي بهذا الشهر', '$days days left this month');
  String get budgetSetLimit => _t('تحديد السقف', 'Set limit');
  String get budgetEditLimit => _t('تعديل السقف', 'Edit limit');
  String get budgetSpentLabel => _t('المصروف هذا الشهر', 'Spent this month');
  String get budgetLimitLabel => _t('السقف', 'Limit');
  String budgetRemaining(String amount) =>
      _t('متبقي $amount', '$amount remaining');
  String budgetOverBy(String amount) =>
      _t('تجاوزت السقف بـ $amount', 'Over by $amount');
  String get budgetDialogTitle =>
      _t('تحديد سقف الإنفاق الشهري', 'Set your monthly spending limit');
  String get budgetDialogNote => _t(
    'راح يتابع هذا السقف مصروف الوصولات المحفوظة كل شهر، ويعيد الحساب من جديد مع كل شهر جديد.',
    'This limit tracks spending from your saved receipts each month, '
        'and resets automatically when a new month starts.',
  );
  String get budgetDialogPlaceholder => _t('مثلاً: 300000', 'e.g. 300000');
  String get budgetClear => _t('إلغاء السقف', 'Remove limit');
  String budgetNearLimitAlert(String amount) => _t(
    'تنبيه: وصلت لـ 80% من ميزانية هذا الشهر ($amount لحد الآن).',
    'Heads up: you\u2019ve reached 80% of this month\u2019s budget ($amount so far).',
  );
  String budgetOverLimitAlert(String amount) => _t(
    'تجاوزت ميزانية هذا الشهر ($amount لحد الآن).',
    'You\u2019ve gone over this month\u2019s budget ($amount so far).',
  );

  String get duplicateTitle => _t('وصل مكرر؟', 'Duplicate receipt?');
  String duplicateMessage(String title) => _t(
    'يوجد وصل محفوظ بعنوان «$title» قد يكون نفسه.',
    'A saved receipt titled “$title” may be the same one.',
  );
  String get duplicateOpen => _t('فتح الموجود', 'Open existing');
  String get duplicateSaveAnyway => _t('حفظ نسخة جديدة', 'Save anyway');
  String get duplicateDiscard => _t('تجاهل الجديد', 'Discard new');
  String get duplicateEvidenceMetadata =>
      _t('تطابق التاريخ والمبلغ والمتجر', 'Same date, amount and store');
  String get duplicateEvidenceImage =>
      _t('الصورة مشابهة للصورة المحفوظة', 'Image is similar to the saved one');
  String get duplicateEvidenceFingerprint =>
      _t('بيانات الوصل مطابقة', 'Receipt data matches');
  String get smartSearchHint => _t(
    'ابحث باسم متجر أو مادة أو مبلغ أو تاريخ',
    'Search a store, item, amount or date',
  );
  String get smartSearchSubtitle => _t(
    'ابحث داخل النصوص والوصولات المحفوظة',
    'Search saved texts and receipts',
  );
  String searchResults(int count) => _t('$count نتيجة', '$count results');
  String get noResults => _t('لا توجد نتائج', 'No results');
  String get clear => _t('مسح', 'Clear');
  String get change => _t('تغيير', 'Change');
  String get matchedIn => _t('مطابق في', 'Matched in');
  String get priceChangesTitle => _t('تغيّر الأسعار', 'Price changes');
  String get priceChangesEmpty => _t(
    'لا توجد أسعار متكررة للمقارنة بعد',
    'No repeated prices to compare yet',
  );
  String get priceChangesHint => _t(
    'تظهر المقارنة عند تكرار الصنف في وصلين على الأقل.',
    'A comparison appears when an item occurs in at least two receipts.',
  );
  String get compareImages =>
      _t('مقارنة الصورة الأصلية بالمعالجة', 'Compare original and processed');
  String get originalImage => _t('الأصلية', 'Original');
  String get processedImage => _t('بعد المعالجة', 'Processed');
  String get compareImagesHint => _t(
    'الصورة الأصلية هي المصدر قبل تطبيق الفلاتر.',
    'The original is the source before filters were applied.',
  );
  String get reminderSaved => _t('تمت إضافة التذكير', 'Reminder added');
  String get reminderUpdated => _t('تم تحديث التذكير', 'Reminder updated');
  String get reminderRemoved => _t('تم حذف التذكير', 'Reminder removed');
  String get invalidReminderDate =>
      _t('اختر تاريخًا صالحًا', 'Choose a valid date');
  String get localOnlyHint => _t(
    'كل التحليل والتخزين يتم على جهازك، ولا تُرفع المستندات دون موافقتك.',
    'All analysis and storage happen on your device; documents are not uploaded without consent.',
  );

  String pagesCount(int count) => _t('$count صفحة', '$count pages');
}

extension AppStringsContext on BuildContext {
  AppStrings get strings =>
      AppStrings(Localizations.localeOf(this).languageCode == 'ar');
}
