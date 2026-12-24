import 'package:flutter/widgets.dart';
import 'package:malnutrition_zscore/malnutrition_calculator.dart';

import '../input_parsing.dart';

/// All user-facing texts, Arabic first, English second.
class AppStrings {
  final bool ar;
  const AppStrings(this.ar);

  static AppStrings of(BuildContext context) =>
      AppStrings(Localizations.localeOf(context).languageCode == 'ar');

  String _t(String arabic, String english) => ar ? arabic : english;

  // ---- General ----
  String get appTitle => _t('حاسبة سوء التغذية', 'Malnutrition calculator');
  String get appSubtitle =>
      _t('5–17 سنة · دليل غزة، مايو 2026', '5–17 years · Gaza guideline, May 2026');
  String get languageToggle => _t('EN', 'ع');
  String get languageTooltip => _t('English', 'العربية');
  String get loading => _t('جاري تحميل جداول الدليل…', 'Loading guideline tables…');
  String get loadFailed => _t(
      'تعذّر تحميل جداول الدليل. أعد تثبيت التطبيق أو تواصل مع الدعم الفني.',
      'Could not load the guideline tables. Reinstall the app or contact support.');
  String get footer => _t(
      'أداة مساعدة للقرار. الحكم السريري يأتي أولاً. المرجع: دليل غزة للعيادات الخارجية لسوء التغذية الحاد، مايو 2026.',
      'Decision support tool. Clinical judgement comes first. Reference: Gaza outpatient malnutrition guideline, May 2026.');

  String get updateReady =>
      _t('نسخة جديدة من التطبيق جاهزة.', 'A new version of the app is ready.');
  String get updateNow => _t('حدّث', 'Update');
  String get updateConfirmTitle =>
      _t('تحديث التطبيق الآن؟', 'Update the app now?');
  String get updateConfirmBody => _t(
      'سيُعاد فتح التطبيق وتُمسح البيانات المدخلة في النموذج.',
      'The app will reload and the data entered in the form will be cleared.');
  String get developedBy => _t('من تطوير', 'Developed by');
  String get linkOpenFailed =>
      _t('تعذّر فتح الرابط.', 'Could not open the link.');

  // ---- Input screen ----
  String get sectionChild => _t('بيانات الطفل', 'Child');
  String get sectionMeasurements => _t('القياسات', 'Measurements');
  String get sectionClinical => _t('العلامات السريرية', 'Clinical signs');
  String get sex => _t('الجنس', 'Sex');
  String get boy => _t('ولد', 'Boy');
  String get girl => _t('بنت', 'Girl');
  String get birthDate => _t('تاريخ الميلاد', 'Date of birth');
  String get measureDate => _t('تاريخ القياس', 'Measurement date');
  String get today => _t('اليوم', 'Today');
  String get change => _t('تغيير', 'Change');
  /// A date the way this language reads it (Arabic: day on the right).
  String date(DateTime d) => formatDate(d, rtl: ar);
  String get dateHint => _t('يوم/شهر/سنة', 'dd/mm/yyyy');
  String get pickFromCalendar => _t('اختر من التقويم', 'Pick from calendar');
  String get weight => _t('الوزن', 'Weight');
  String get height => _t('الطول', 'Height');
  String get muac => _t('محيط منتصف الذراع (MUAC)', 'MUAC');
  String get notMeasurable =>
      _t('تعذّر قياس الوزن أو الطول', 'Weight or height cannot be measured');
  String get notMeasurableHint => _t(
      'يصبح المواك مطلوباً. اترك ما لم يُقَس فارغاً.',
      'MUAC becomes required. Leave empty what was not measured.');
  String get optional => _t('اختياري', 'Optional');
  String get oedema => _t('الوذمة الثنائية', 'Bilateral oedema');
  String get oedemaNone => _t('لا يوجد', 'None');
  String get winterClothes =>
      _t('الطفل يلبس ملابس شتوية', 'Child is wearing winter clothes');
  String get winterClothesHint => _t(
      'سيُخصم 300 غم تحت 10 سنوات، و400 غم من 10 سنوات',
      '300 g is subtracted under 10 years, 400 g from 10 years');
  String get calculate => _t('احسب النتيجة', 'Calculate');
  String get clearForm => _t('مسح النموذج', 'Clear form');
  String get clearConfirmTitle => _t('مسح النموذج؟', 'Clear the form?');
  String get clearConfirmBody =>
      _t('سيتم مسح كل البيانات المدخلة.', 'All entered data will be removed.');
  String get cancel => _t('إلغاء', 'Cancel');
  String get clear => _t('مسح', 'Clear');

  String ageLine(int months) {
    final y = months ~/ 12, m = months % 12;
    final colon = ltr('$y:$m');
    return ar
        ? 'العمر: ${_years(y)}${m == 0 ? '' : ' و${_months(m)}'} · $months شهراً ($colon)'
        : 'Age: ${ageWords(months)} · $months months ($colon)';
  }

  /// "10 سنوات و3 أشهر" / "10 years 3 months"
  String ageWords(int months) {
    final y = months ~/ 12, m = months % 12;
    return ar
        ? '${_years(y)}${m == 0 ? '' : ' و${_months(m)}'}'
        : '${_en(y, 'year')}${m == 0 ? '' : ' ${_en(m, 'month')}'}';
  }

  static String _en(int n, String unit) => '$n $unit${n == 1 ? '' : 's'}';

  String _years(int y) => switch (y) {
        1 => 'سنة',
        2 => 'سنتان',
        >= 3 && <= 10 => '$y سنوات',
        _ => '$y سنة',
      };

  String _months(int m) => switch (m) {
        1 => 'شهر واحد',
        2 => 'شهران',
        >= 3 && <= 10 => '$m أشهر',
        _ => '$m شهراً',
      };

  // ---- Validation ----
  String get errSex => _t('اختر الجنس.', 'Choose the sex.');
  String get errBirthDate => _t('اختر تاريخ الميلاد.', 'Choose the date of birth.');
  String get errDateIncomplete => _t(
      'أكمل التاريخ: يوم/شهر/سنة (مثال: 01/03/2016).',
      'Complete the date: dd/mm/yyyy (e.g. 01/03/2016).');
  String get errDateInvalid => _t(
      'هذا التاريخ غير موجود. راجع اليوم والشهر.',
      'This date does not exist. Check the day and month.');
  String get errBirthAfterMeasure => _t(
      'تاريخ الميلاد بعد تاريخ القياس. راجع التاريخين.',
      'Date of birth is after the measurement date. Check both dates.');
  String get errAgeRange => _t(
      'الدليل يغطي الأطفال من 5 إلى 17 سنة فقط (من 5 سنوات حتى 17 سنة و11 شهراً). لا يمكن استخدام الحاسبة لهذا العمر.',
      'The guideline covers children 5–17 years only (5 years to 17 years 11 months). The calculator cannot be used for this age.');
  String get errCalculation =>
      _t('تعذّر الحساب. راجع القيم المدخلة.', 'Could not calculate. Check the values.');

  String get errMuacRequired => _t(
      'المواك مطلوب عندما لا يُقاس الوزن أو الطول.',
      'MUAC is required when weight or height is not measured.');

  String numberError(NumberError e, String example) => switch (e) {
        NumberError.empty => _t('هذا الحقل مطلوب.', 'This field is required.'),
        NumberError.invalid =>
          _t('أدخل رقماً صحيحاً (مثال: $example).', 'Enter a number (e.g. $example).'),
        NumberError.tooManyDecimals => _t(
            'رقم عشري واحد فقط بعد الفاصلة (مثال: $example).',
            'Only one decimal allowed (e.g. $example).'),
        NumberError.notWhole => _t('أدخل رقماً بدون كسور (مثال: $example).',
            'Whole number only (e.g. $example).'),
      };

  String rangeWeight() => _t(
      'الوزن يجب أن يكون بين ${kWeightMinKg.toInt()} و${kWeightMaxKg.toInt()} كغ.',
      'Weight must be between ${kWeightMinKg.toInt()} and ${kWeightMaxKg.toInt()} kg.');
  String rangeHeight() => _t(
      'الطول يجب أن يكون بين ${kHeightMinCm.toInt()} و${kHeightMaxCm.toInt()} سم.',
      'Height must be between ${kHeightMinCm.toInt()} and ${kHeightMaxCm.toInt()} cm.');
  String rangeMuac() => _t(
      'المواك يجب أن يكون بين $kMuacMinMm و$kMuacMaxMm ملم. تأكد أن القراءة بالملم وليس بالسم.',
      'MUAC must be between $kMuacMinMm and $kMuacMaxMm mm. Check it is in mm, not cm.');

  // ---- Result screen ----
  String get resultTitle => _t('النتيجة', 'Result');
  String get overallResult => _t('النتيجة النهائية', 'Overall result');
  String get eligible =>
      _t('مؤهل لبرنامج التغذية', 'Eligible for the nutrition programme');
  String get yes => _t('نعم', 'Yes');
  String get no => _t('لا', 'No');
  String get referInpatientBanner => _t(
      'حوّل الطفل للعلاج داخل المستشفى (المبيت)',
      'Refer to inpatient care');
  String get indicators => _t('المؤشرات', 'Indicators');
  String get measurements => _t('القياسات', 'Measurements');
  String get ageLabel => _t('العمر', 'Age');
  String ageValue(int months) => ar
      ? '${ageWords(months)} · $months شهراً'
      : '${ageWords(months)} · $months months';
  String get weightEntered => _t('الوزن المُدخل', 'Weight entered');
  String get weightUsed => _t('الوزن المستخدم في الحساب', 'Weight used');
  String get heightLabel => _t('الطول', 'Height');
  String get kg => _t('كغ', 'kg');
  String get cm => _t('سم', 'cm');
  String get mm => _t('ملم', 'mm');
  String get bmi => _t('مؤشر كتلة الجسم (BMI)', 'BMI');
  String get bmiForAge => _t('BMI للعمر', 'BMI-for-age');
  String get weightForAge => _t('الوزن للعمر', 'Weight-for-age');
  String get muacTable2 => _t('المواك (جدول 2)', 'MUAC (Table 2)');
  String get zScore => 'z-score';
  String get notCalculated60 => _t(
      'لا يُحسب في عمر 60 شهراً (الجداول تبدأ من 61 شهراً)',
      'Not calculated at 60 months (tables start at 61 months)');
  String get wfaNotApplicable => _t(
      'لا ينطبق بعد عمر 10 سنوات', 'Not applicable after 10 years');
  String get notMeasured => _t('لم يُقَس', 'Not measured');
  String get noClassification => _t(
      'لا يوجد تصنيف: لم يُقَس المواك',
      'No category: MUAC was not measured');
  String get notes => _t('تنبيهات', 'Notices');
  String get newChild => _t('طفل جديد', 'New child');
  String get editDetails => _t('تعديل البيانات', 'Edit details');

  // ---- Add to Home Screen guide (web, iPhone) ----
  String get installHow => _t('طريقة التثبيت', 'How to install');
  String get guideTitle =>
      _t('ثبّت التطبيق على شاشتك الرئيسية', 'Add the app to your Home Screen');
  String get guideSubtitle => _t('ليعمل بدون إنترنت، مثل أي تطبيق.',
      'So it works without internet, like any other app.');
  String get guideStepSafari =>
      _t('افتح هذا الرابط في Safari', 'Open this link in Safari');
  String get guideStepSafariHint => _t(
      'الإضافة إلى الشاشة الرئيسية تعمل من Safari. انسخ الرابط والصقه هناك.',
      'Adding to the Home Screen works from Safari. Copy the link and paste it there.');
  String get guideStepShare => _t('اضغط زر «مشاركة» أسفل الشاشة',
      'Tap the Share button at the bottom of the screen');
  String get guideStepShareHint => _t(
      'في iOS 26: اضغط زر ••• أولاً، ثم «مشاركة».',
      'On iOS 26: tap the ••• button first, then Share.');
  String get guideStepAdd => _t('اختر «إضافة إلى الشاشة الرئيسية»',
      'Choose "Add to Home Screen"');
  String get guideStepAddHint => _t('مرّر القائمة للأسفل إن لم تجده.',
      'Scroll down the list if you do not see it.');
  String get guideStepOpen => _t('اضغط «إضافة»، ثم افتح التطبيق من أيقونته',
      'Tap "Add", then open the app from its icon');
  String get guideStepOpenHint => _t(
      'افتحه أول مرة وأنت متصل بالإنترنت حتى تُحفظ ملفاته.',
      'Open it the first time while online so its files are saved.');
  String get guideDone => _t('بعدها يعمل بدون إنترنت، حتى في وضع الطيران.',
      'After that it works without internet, even in airplane mode.');
  String get guideGotIt => _t('فهمت', 'Got it');
  String get installReminder => _t(
      'أضف التطبيق للشاشة الرئيسية ليعمل بدون إنترنت.',
      'Add the app to your Home Screen so it works offline.');
  String get installReminderHow => _t('كيف؟', 'How?');
  String get close => _t('إغلاق', 'Close');

  /// Full category name, e.g. "سوء تغذية حاد متوسط (MAM)".
  String status(NutritionStatus s) => switch (s) {
        NutritionStatus.sam =>
          _t('سوء تغذية حاد شديد (SAM)', 'Severe acute malnutrition (SAM)'),
        NutritionStatus.mam =>
          _t('سوء تغذية حاد متوسط (MAM)', 'Moderate acute malnutrition (MAM)'),
        NutritionStatus.normal => _t('طبيعي', 'Normal'),
        NutritionStatus.notApplicable => _t('لا ينطبق', 'Not applicable'),
      };

  /// Category name without the code, for the result headline.
  String statusName(NutritionStatus s) => switch (s) {
        NutritionStatus.sam =>
          _t('سوء تغذية حاد شديد', 'Severe acute malnutrition'),
        NutritionStatus.mam =>
          _t('سوء تغذية حاد متوسط', 'Moderate acute malnutrition'),
        NutritionStatus.normal => _t('طبيعي', 'Normal'),
        NutritionStatus.notApplicable => _t('لا ينطبق', 'Not applicable'),
      };

  /// Short label for status pills.
  String statusShort(NutritionStatus s) => switch (s) {
        NutritionStatus.sam => 'SAM',
        NutritionStatus.mam => 'MAM',
        NutritionStatus.normal => _t('طبيعي', 'Normal'),
        NutritionStatus.notApplicable => _t('لا ينطبق', 'N/A'),
      };

  String notice(Notice n) => switch (n) {
        Notice.oedemaReferInpatient => _t(
            'يوجد وذمة ثنائية: حسب الدليل يُحوَّل الطفل للعلاج داخل المستشفى (المبيت)، والتصنيف النهائي SAM.',
            'Bilateral oedema: the guideline says refer for inpatient care. Overall category is SAM.'),
        Notice.severeOedemaComplication => _t(
            'وذمة +++ تُعتبر مضاعفة (حسب مخطط القرار في الدليل).',
            'Oedema +++ counts as a complication (guideline decision tree).'),
        Notice.bmiStartsAt61Months => _t(
            'عمر 60 شهراً بالضبط: جداول BMI للعمر والوزن للعمر تبدأ من 61 شهراً، لذلك التصنيف بالمواك فقط.',
            'Age exactly 60 months: BMI-for-age and weight-for-age tables start at 61 months, so only MUAC is used.'),
        Notice.weightHeightNotMeasured => _t(
            'التصنيف بدون BMI للعمر لأن الوزن أو الطول لم يُقَس. قِسهما عند أول فرصة.',
            'The category does not include BMI-for-age because weight or height was not measured. Measure them as soon as possible.'),
        Notice.borderlineMuacBoy14Plus => _t(
            'ولد عمره 14 سنة أو أكثر والمواك قريب من حد القطع (أقل من 5 ملم فوقه). الدليل يوصي بتحويل الأولاد الذين على الحد.',
            'Boy aged 14+ with MUAC close to the cut-off (less than 5 mm above it). The guideline says borderline boys should be referred.'),
        Notice.clothesCorrectionApplied => _t(
            'تم خصم وزن الملابس الشتوية (300 غم تحت 10 سنوات، 400 غم من 10 سنوات). سجّل الخصم في ملف الطفل.',
            'Winter clothes correction applied (300 g under 10 years, 400 g from 10 years). Record it in the child\'s notes.'),
        Notice.onCutoffLine => _t(
            'القيمة على خط القطع: التصنيف حسب الجدول المطبوع في الدليل، ورقم z-score للمعلومة فقط.',
            'The value is on the cut-off line: the category follows the printed guideline table; the z-score number is for information only.'),
      };
}
