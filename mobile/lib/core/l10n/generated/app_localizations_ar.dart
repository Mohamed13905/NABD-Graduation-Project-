// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class L10nAr extends L10n {
  L10nAr([String locale = 'ar']) : super(locale);

  @override
  String get appName => 'نبض';

  @override
  String get switchLanguage => 'Switch to English';

  @override
  String get useLightMode => 'استخدام الوضع الفاتح';

  @override
  String get useDarkMode => 'استخدام الوضع الداكن';

  @override
  String get retry => 'حاول مرة أخرى';

  @override
  String get cancel => 'إلغاء';

  @override
  String get errorOffline =>
      'تعذر الوصول إلى الخادم. تحقق من الاتصال وحاول مرة أخرى.';

  @override
  String get errorTimeout =>
      'استغرق الخادم وقتًا طويلًا في الرد. حاول مرة أخرى.';

  @override
  String get errorUnauthorized => 'انتهت جلستك. سجّل الدخول مرة أخرى.';

  @override
  String get errorForbidden => 'ليس لديك صلاحية الوصول إلى هذا.';

  @override
  String get errorNotFound => 'لم يتم العثور على المطلوب.';

  @override
  String get errorConflict =>
      'حدث تغيير في هذه الأثناء. أعد التحميل وحاول مرة أخرى.';

  @override
  String get errorValidation => 'راجع البيانات المدخلة وحاول مرة أخرى.';

  @override
  String get errorRateLimited =>
      'طلبات كثيرة جدًا. انتظر دقيقة وحاول مرة أخرى.';

  @override
  String get errorUnavailable => 'الخدمة غير متاحة الآن. حاول لاحقًا.';

  @override
  String get errorUnexpected => 'حدث خطأ ما. حاول مرة أخرى.';

  @override
  String get startupFailed => 'تعذر تشغيل التطبيق.';

  @override
  String get menu => 'القائمة';

  @override
  String get signOut => 'تسجيل الخروج';

  @override
  String get errorBadLogin =>
      'البريد الإلكتروني أو كلمة المرور غير صحيحة، أو كثرت المحاولات. انتظر 15 دقيقة أو أعد تعيين كلمة المرور.';

  @override
  String get errorBadCode => 'الرمز غير صحيح أو انتهت صلاحيته.';

  @override
  String get errorUnconfirmed =>
      'لم يتم تأكيد هذا البريد بعد. أنشئ الحساب مرة أخرى بالبريد نفسه لتحصل على رمز جديد.';

  @override
  String get errorInactive => 'هذا الحساب غير مفعّل. تواصل مع العيادة.';

  @override
  String get errorClinicNotFound => 'لا توجد عيادة مفعّلة بهذا الرمز.';

  @override
  String get chooseClinic => 'اختر عيادتك';

  @override
  String get chooseClinicLead =>
      'أدخل الرمز الذي أعطته لك عيادتك، أو تابع مع العيادة أدناه.';

  @override
  String get clinicCode => 'رمز العيادة';

  @override
  String get clinicCodeInvalid =>
      'استخدم حروفًا إنجليزية صغيرة أو أرقامًا أو شرطات';

  @override
  String get findClinic => 'بحث عن العيادة';

  @override
  String get changeClinic => 'تغيير العيادة';

  @override
  String get welcomeBack => 'مرحبًا بعودتك!';

  @override
  String get signIn => 'تسجيل الدخول';

  @override
  String get email => 'البريد الإلكتروني';

  @override
  String get emailInvalid => 'أدخل بريدًا إلكترونيًا صحيحًا';

  @override
  String get password => 'كلمة المرور';

  @override
  String get passwordRequired => 'أدخل كلمة المرور';

  @override
  String get passwordWeak => 'استخدم 8 أحرف على الأقل، منها حرف ورقم';

  @override
  String get showPassword => 'إظهار كلمة المرور';

  @override
  String get hidePassword => 'إخفاء كلمة المرور';

  @override
  String get forgotPassword => 'نسيت كلمة المرور؟';

  @override
  String get noAccount => 'ليس لديك حساب؟';

  @override
  String get haveAccount => 'لديك حساب بالفعل؟';

  @override
  String get createAccount => 'إنشاء حساب';

  @override
  String get registerLead => 'سجّل كمريض للمتابعة';

  @override
  String get fullName => 'الاسم الكامل';

  @override
  String get fullNameRequired => 'الاسم مطلوب';

  @override
  String get gender => 'النوع';

  @override
  String get male => 'ذكر';

  @override
  String get female => 'أنثى';

  @override
  String get genderRequired => 'اختر النوع';

  @override
  String get dateOfBirth => 'تاريخ الميلاد';

  @override
  String get dateOfBirthRequired => 'تاريخ الميلاد مطلوب';

  @override
  String get confirmEmail => 'تأكيد البريد الإلكتروني';

  @override
  String get confirm => 'تأكيد';

  @override
  String get changeEmail => 'تغيير البريد الإلكتروني';

  @override
  String get code => 'الرمز المكوّن من 6 أرقام';

  @override
  String get sendNewCode => 'إرسال رمز جديد';

  @override
  String get resetPassword => 'إعادة تعيين كلمة المرور';

  @override
  String get resetLead => 'أدخل بريدك الإلكتروني وسنرسل لك رمزًا.';

  @override
  String get sendCode => 'إرسال الرمز';

  @override
  String get newPassword => 'كلمة المرور الجديدة';

  @override
  String get changePassword => 'تغيير كلمة المرور';

  @override
  String get passwordChanged =>
      'تم تغيير كلمة المرور. سجّل الدخول بالكلمة الجديدة.';

  @override
  String get yourSpecialties => 'تخصصاتك';

  @override
  String get staffTitle => 'استخدم موقع نبض';

  @override
  String get staffBody => 'أدِر العيادة من الموقع. هنا يمكنك متابعة أرقامها.';

  @override
  String codeSentTo(String email) {
    return 'أدخل الرمز المرسل إلى $email. تنتهي صلاحيته خلال 10 دقائق.';
  }

  @override
  String resetSentTo(String email) {
    return 'إذا كان هناك حساب باسم $email فقد أرسلنا إليه رمزًا.';
  }

  @override
  String sendNewCodeIn(int seconds) {
    return 'إرسال رمز جديد خلال $seconds ث';
  }

  @override
  String continueWith(String clinic) {
    return 'المتابعة مع $clinic';
  }

  @override
  String hello(String name) {
    return 'مرحبًا $name';
  }

  @override
  String demoCode(String code) {
    return 'البيانات التجريبية لا ترسل بريدًا. استخدم $code.';
  }

  @override
  String get triageTitle => 'نبض AI';

  @override
  String get triageCard => 'صف أعراضك، ويراجع طبيب كل محادثة.';

  @override
  String get newConversation => 'محادثة جديدة';

  @override
  String get previousChats => 'المحادثات السابقة';

  @override
  String get noConversations => 'لا توجد محادثات بعد';

  @override
  String get specialtyFixed => 'يبقى التخصص نفسه طوال المحادثة.';

  @override
  String get triageConsent =>
      'أوافق على أن تعالج خدمة ذكاء اصطناعي رسائلي، وأن يراجعها طبيب.';

  @override
  String get emergencyBar =>
      'حالة طارئة؟ اتصل بـ 123 فورًا. هذا المساعد لا يشخّص.';

  @override
  String get emergencyTitle => 'رُصدت علامات خطر';

  @override
  String get emergencyBody =>
      'اتصل بـ 123 أو توجّه إلى أقرب طوارئ الآن. لا تنتظر رد الطبيب. تم تنبيه فريقنا الطبي.';

  @override
  String get call123 => 'اتصل بـ 123';

  @override
  String get callClinic => 'اتصل بالعيادة';

  @override
  String get understood => 'فهمت';

  @override
  String get chatStopped => 'توقفت هذه المحادثة لاحتمال وجود حالة طارئة.';

  @override
  String get askAi => 'صف أعراضك…';

  @override
  String get send => 'إرسال';

  @override
  String get attach => 'إرفاق ملف';

  @override
  String get removeFile => 'إزالة الملف';

  @override
  String get takePhoto => 'التقاط صورة';

  @override
  String get choosePhoto => 'اختيار صورة';

  @override
  String get choosePdf => 'اختيار ملف PDF';

  @override
  String get aiThinking => 'يكتب نبض AI الآن. قد يستغرق ذلك دقيقة.';

  @override
  String get aiMissed =>
      'حُفظت رسالتك لكن لم يرد نبض AI. أعد المحاولة أو تابع الكتابة أو أنهِ المحادثة.';

  @override
  String get delete => 'حذف';

  @override
  String get aiDisclaimer => 'قد يخطئ الذكاء الاصطناعي ولا يغني عن الطبيب.';

  @override
  String get assessmentReady =>
      'يوجد تقييم مبدئي جاهز للطبيب. أنهِ المحادثة لإرسالها للمراجعة.';

  @override
  String get otherSpecialty => 'اختيار تخصص آخر';

  @override
  String get endConversation => 'إنهاء المحادثة';

  @override
  String get endQuestion => 'إنهاء هذه المحادثة؟';

  @override
  String get endBody =>
      'لن تتمكن من إرسال رسائل أخرى. ستُرسل المحادثة إلى طبيب للمراجعة وتبقى ضمن محادثاتك السابقة.';

  @override
  String get keepChatting => 'متابعة المحادثة';

  @override
  String get endedTitle => 'انتهت هذه المحادثة وأُرسلت للمراجعة الطبية.';

  @override
  String get endedBody => 'سيراجعها طبيب، وستظهر النتيجة هنا.';

  @override
  String get quickChestPain => 'ألم بالصدر';

  @override
  String get quickHeadache => 'صداع';

  @override
  String get quickSince => 'منذ 3 أيام';

  @override
  String get quickNoAllergies => 'لا توجد حساسية';

  @override
  String get statusInProgress => 'جارية';

  @override
  String get statusPending => 'بانتظار مراجعة الطبيب';

  @override
  String get statusConfirmed => 'أكده الطبيب';

  @override
  String get statusEdited => 'عدّلها الطبيب';

  @override
  String get statusRequired => 'مطلوب موعد';

  @override
  String get statusAppointmentPending => 'الموعد قيد التأكيد';

  @override
  String get statusAppointmentConfirmed => 'تم تأكيد الموعد';

  @override
  String get doctorReview => 'مراجعة الطبيب';

  @override
  String get doctorResponse => 'رد الطبيب';

  @override
  String get confirmedResponse => 'رد أكّده الطبيب';

  @override
  String get noticeConfirmed =>
      'راجع الطبيب محادثتك، وأكّد المعلومات والإرشادات التي قدّمها نبض AI.';

  @override
  String get noticeEdited =>
      'راجع الطبيب محادثتك. ستجد رد الطبيب المُحدَّث بالأسفل.';

  @override
  String get noticeRequired =>
      'بعد مراجعة محادثتك، يوصي الطبيب بحجز موعد لتقييم حالتك.';

  @override
  String get noticePending =>
      'وصل طلب موعدك. يتأكد الموعد بعد أن تؤكد العيادة توفره ويكتمل الدفع.';

  @override
  String get noticeAppointment => 'تم تأكيد موعدك.';

  @override
  String get errorEnded => 'انتهت هذه المحادثة. ابدأ محادثة جديدة.';

  @override
  String get errorAiUnavailable => 'المحادثة الذكية غير متاحة لهذا التخصص.';

  @override
  String get errorFileType => 'اختر صورة JPG أو PNG أو WebP، أو ملف PDF.';

  @override
  String get errorFileSize => 'يجب ألا يتجاوز حجم الملف 10 ميجابايت.';

  @override
  String get errorPicker => 'تعذر فتح الملف. تحقق من أذونات التطبيق.';

  @override
  String dutyOpen(String specialty, String time) {
    return '$specialty متاح الآن حتى $time. اتصل بـ 123 أولًا رغم ذلك.';
  }

  @override
  String dutyClosed(String specialty, String day, String time) {
    return '$specialty مغلق الآن ويفتح يوم $day الساعة $time. لا تنتظر حتى ذلك الحين.';
  }

  @override
  String dutyNone(String specialty) {
    return 'لا توجد مواعيد عمل مسجلة لتخصص $specialty. لا تنتظر.';
  }

  @override
  String get reviewsTitle => 'مراجعة الذكاء الاصطناعي';

  @override
  String get reviewsCard => 'محادثات بانتظار قرارك';

  @override
  String get filterAll => 'الكل';

  @override
  String get reviewsEmpty => 'لا يوجد ما يحتاج مراجعة.';

  @override
  String get reviewsInProgress =>
      'المحادثات الجارية خاصة بالمريض، وتظهر هنا بعد أن ينهيها.';

  @override
  String get tabSummary => 'الملخص';

  @override
  String get tabTranscript => 'نص المحادثة';

  @override
  String get urgencyUrgent => 'عاجل';

  @override
  String get urgencyEmergency => 'طارئ';

  @override
  String get warningSigns => 'علامات الخطر ومؤشرات الخطورة';

  @override
  String get emergencyWaiting =>
      'طُلب من المريض الاتصال بـ 123. إذا لم يؤكد أحد الاطلاع خلال خمس دقائق، يُنبَّه المسؤولون مرة أخرى.';

  @override
  String get acknowledge => 'اطّلعت على الحالة';

  @override
  String get acknowledged => 'اطّلع أحد أفراد الفريق على هذه الحالة الطارئة.';

  @override
  String get aiWritten => 'كتبه الذكاء الاصطناعي. راجعه مع نص المحادثة.';

  @override
  String get summaryMissing =>
      'ملخص الذكاء الاصطناعي غير جاهز. اسحب للأسفل للتحديث، أو قرر بناءً على نص المحادثة.';

  @override
  String get aiSummary => 'ملخص الذكاء الاصطناعي';

  @override
  String get aiAssessment => 'التقييم المبدئي للذكاء الاصطناعي';

  @override
  String get symptoms => 'الأعراض';

  @override
  String get medicalHistory => 'التاريخ المرضي';

  @override
  String get patientAnswers => 'إجابات المريض';

  @override
  String get measurements => 'القياسات';

  @override
  String get recommendations => 'توصيات الذكاء الاصطناعي';

  @override
  String get aiResponse => 'رد الذكاء الاصطناعي الأصلي (للمريض)';

  @override
  String get sources => 'المصادر';

  @override
  String get patient => 'المريض';

  @override
  String get hiddenFromPatient => 'تقييم لا يراه المريض';

  @override
  String get doctorDecision => 'قرار الطبيب';

  @override
  String get decidedConfirm => 'أكّد رد الذكاء الاصطناعي';

  @override
  String get decidedEdit => 'عدّل رد الذكاء الاصطناعي';

  @override
  String get decidedAppointment => 'طلب حجز موعد';

  @override
  String get decidedByYou => 'بواسطتك';

  @override
  String get decidedByOther => 'بواسطة طبيب آخر';

  @override
  String get reasonStaffOnly => 'سبب الموعد (للفريق الطبي فقط)';

  @override
  String get editedResponse => 'رد الطبيب المُرسل إلى المريض';

  @override
  String get actionConfirm => 'تأكيد رد الذكاء الاصطناعي';

  @override
  String get actionEdit => 'تعديل';

  @override
  String get actionAppointment => 'طلب موعد';

  @override
  String get confirmExplain => 'يستلم المريض هذا النص كما هو.';

  @override
  String get originalNotSent =>
      'رد الذكاء الاصطناعي الأصلي (للاطلاع فقط ولا يُرسل)';

  @override
  String get yourResponse => 'ردك على المريض';

  @override
  String get patientNotified => 'سيصل للمريض هذا الإشعار:';

  @override
  String get sendConfirm => 'تأكيد وإرسال';

  @override
  String get sendEdited => 'إرسال الرد المعدّل';

  @override
  String get sendAppointment => 'إرسال طلب الموعد';

  @override
  String get noAiResponse =>
      'لا يوجد رد من الذكاء الاصطناعي لتأكيده. اكتب ردك أو اطلب موعدًا.';

  @override
  String get decisionSent => 'أُرسل قرارك إلى المريض.';

  @override
  String get errorReviewStale =>
      'تغيّرت هذه المراجعة وتم تحديثها الآن. راجعها ثم أعد المحاولة.';

  @override
  String get errorReviewDecided => 'صدر قرار في هذه المراجعة بالفعل.';

  @override
  String get errorReviewAssigned => 'هذه المراجعة مُسندة إلى طبيب آخر.';

  @override
  String reviewsWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count بالانتظار',
      few: '$count بالانتظار',
      two: 'اثنتان بالانتظار',
      one: 'واحدة بالانتظار',
      zero: 'لا شيء بالانتظار',
    );
    return '$_temp0';
  }

  @override
  String get appointmentsTitle => 'مواعيدي';

  @override
  String get appointmentsCard => 'احجز زيارة أو ادفع أو غيّر الموعد';

  @override
  String get bookTitle => 'حجز موعد';

  @override
  String get bookLinked => 'طلب طبيبك رؤيتك، وهذا الحجز استجابة لطلبه.';

  @override
  String get specialty => 'التخصص';

  @override
  String get branch => 'الفرع';

  @override
  String get doctor => 'الطبيب';

  @override
  String get day => 'اليوم';

  @override
  String get time => 'الوقت';

  @override
  String get noDoctors => 'لا يوجد طبيب متاح هنا الآن. جرّب فرعًا آخر.';

  @override
  String get noDays => 'لا توجد مواعيد متاحة لهذا الطبيب الآن.';

  @override
  String get noTimes => 'لا توجد أوقات متبقية في هذا اليوم. اختر يومًا آخر.';

  @override
  String get clinicTimes => 'الأوقات بتوقيت العيادة، وهو مختلف عن توقيت هاتفك.';

  @override
  String get reserveTime => 'احجز هذا الوقت';

  @override
  String get total => 'الإجمالي';

  @override
  String get free => 'مجاني';

  @override
  String get payTitle => 'الدفع';

  @override
  String get payMethod => 'طريقة الدفع';

  @override
  String get payCard => 'بطاقة ائتمان أو خصم';

  @override
  String get payWallet => 'محفظة إلكترونية';

  @override
  String get payNoMethods =>
      'الدفع الإلكتروني غير متاح الآن. تواصل مع العيادة للحجز.';

  @override
  String get payRule => 'لا يتأكد الموعد إلا بعد أن يستلم نظام العيادة الدفعة.';

  @override
  String get confirmBooking => 'تأكيد الحجز';

  @override
  String get phone => 'رقم الهاتف';

  @override
  String get phoneNeeded => 'تحتاج شركة الدفع إلى رقم هاتفك، وسيُحفظ في ملفك.';

  @override
  String get phoneInvalid => 'أدخل رقم هاتف صحيحًا.';

  @override
  String get saveAndPay => 'حفظ ودفع';

  @override
  String get otherTime => 'اختيار وقت آخر';

  @override
  String get holdOver => 'لم يعد هذا الوقت محجوزًا لك.';

  @override
  String get securePayment => 'دفع آمن';

  @override
  String get paymentWaiting => 'في انتظار نتيجة الدفع…';

  @override
  String get paymentWaitingBody =>
      'تتحدث هذه الصفحة تلقائيًا. يمكنك أيضًا المغادرة ومتابعة النتيجة في مواعيدك.';

  @override
  String get openPayment => 'فتح صفحة الدفع';

  @override
  String get notPaidOther => 'لم أدفع بعد. اختيار طريقة أخرى';

  @override
  String get bookingConfirmed => 'تم تأكيد الحجز';

  @override
  String get paymentFailed => 'لم تتم عملية الدفع';

  @override
  String get paymentFailedBody =>
      'لم يتم تأكيد موعدك. يمكنك المحاولة مرة أخرى.';

  @override
  String get paidTooLate => 'وصلت دفعتك لكن تعذّر حجز الموعد';

  @override
  String get paidTooLateBody => 'ستراجع العيادة استرداد المبلغ.';

  @override
  String get paymentRefunded => 'تم رد المبلغ المدفوع';

  @override
  String get upcoming => 'القادمة';

  @override
  String get past => 'السابقة';

  @override
  String get waitingPayment => 'بانتظار الدفع';

  @override
  String get noAppointments => 'لا توجد مواعيد بعد';

  @override
  String get completePayment => 'إكمال الدفع';

  @override
  String get reschedule => 'تغيير الموعد';

  @override
  String get moveHere => 'نقل الموعد لهذا الوقت';

  @override
  String get moved => 'تم نقل موعدك.';

  @override
  String get cancelAppointment => 'إلغاء الموعد';

  @override
  String get cancelQuestion => 'إلغاء هذا الموعد؟';

  @override
  String get cancelBody =>
      'سيصبح الوقت متاحًا لغيرك. إذا كنت قد دفعت، ستراجع العيادة استرداد المبلغ.';

  @override
  String get keepIt => 'الاحتفاظ به';

  @override
  String get visitCompleted => 'مكتمل';

  @override
  String get visitNoShow => 'لم تحضر';

  @override
  String get visitCancelled => 'ملغي';

  @override
  String get visitExpired => 'انتهت المهلة';

  @override
  String get demoPayment => 'صفحة دفع تجريبية';

  @override
  String get demoPaymentBody =>
      'تفتح هنا صفحة Paymob الآمنة في النظام الحقيقي. لن يُخصم أي مبلغ.';

  @override
  String get demoPay => 'محاكاة دفع ناجح';

  @override
  String get demoFail => 'محاكاة دفع فاشل';

  @override
  String get errorSlotTaken => 'حُجز هذا الوقت للتو. اختر وقتًا آخر.';

  @override
  String get errorPatientBusy => 'لديك موعد آخر في هذا الوقت.';

  @override
  String get errorInQueue => 'أنت بالفعل في قائمة الانتظار لهذه الزيارة.';

  @override
  String get errorClosed => 'لم يعد من الممكن تغيير هذا الموعد.';

  @override
  String get errorHoldExpired => 'انتهت مهلة الحجز. اختر وقتًا من جديد.';

  @override
  String get errorNotBookable => 'هذا التخصص لا يقبل الحجز الآن.';

  @override
  String get errorPayment => 'خدمة الدفع غير متاحة الآن. حاول مرة أخرى.';

  @override
  String get errorNoRequest => 'طلب طبيبك مرتبط بحجز بالفعل.';

  @override
  String heldUntil(String time) {
    return 'محجوز لك حتى الساعة $time';
  }

  @override
  String pay(String amount) {
    return 'ادفع $amount';
  }

  @override
  String get messagesTitle => 'الرسائل';

  @override
  String get messagesCardPatient => 'راسل طبيبًا لديك زيارة معه';

  @override
  String get messagesCardDoctor => 'الرد على مرضاك';

  @override
  String get noThreadsPatient => 'احجز موعدًا لتتمكن من مراسلة الطبيب.';

  @override
  String get noThreadsDoctor =>
      'لا توجد رسائل بعد. يظهر هنا المرضى الذين لديهم زيارة.';

  @override
  String get searchName => 'ابحث بالاسم';

  @override
  String get noMatches => 'لا توجد محادثات مطابقة';

  @override
  String get noMessages => 'لا توجد رسائل بعد.';

  @override
  String get firstMessage => 'لا توجد رسائل بعد. اكتب الرسالة الأولى.';

  @override
  String get writeMessage => 'اكتب رسالة…';

  @override
  String get you => 'أنت:';

  @override
  String get photo => 'صورة';

  @override
  String get voiceNote => 'رسالة صوتية';

  @override
  String get video => 'فيديو';

  @override
  String get yesterday => 'أمس';

  @override
  String get receiptSent => 'أُرسلت';

  @override
  String get receiptDelivered => 'وصلت';

  @override
  String get receiptRead => 'قُرئت';

  @override
  String get sending => 'جارٍ الإرسال…';

  @override
  String get doctorEmergencyTitle => 'حالة طارئة في تخصصك';

  @override
  String get doctorEmergencyBody =>
      'رصدت محادثة الذكاء الاصطناعي علامة خطر وطلبت من المريض الاتصال بـ 123. يُرجى مراجعتها الآن.';

  @override
  String get openReview => 'فتح المراجعة';

  @override
  String get later => 'لاحقًا';

  @override
  String get errorThread => 'لا يمكنك مراسلة هذا الشخص.';

  @override
  String get errorNoApp => 'لا يوجد تطبيق على هذا الهاتف يفتح هذا الملف.';

  @override
  String messagesUnread(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count رسالة غير مقروءة',
      many: '$count رسالة غير مقروءة',
      few: '$count رسائل غير مقروءة',
      two: 'رسالتان غير مقروءتين',
      one: 'رسالة واحدة غير مقروءة',
      zero: 'لا توجد رسائل غير مقروءة',
    );
    return '$_temp0';
  }

  @override
  String get physioTitle => 'العلاج الطبيعي الذكي';

  @override
  String get physioEntry => 'أدِّ تمارينك الموصوفة بمساعدة الكاميرا';

  @override
  String get physioExercises => 'التمارين الموصوفة';

  @override
  String get physioNoExercises => 'لم يضف أخصائي العلاج الطبيعي تمارين بعد.';

  @override
  String get physioHistory => 'جلساتي';

  @override
  String get physioNoSessions => 'لا توجد جلسات بعد.';

  @override
  String get physioAwaiting => 'بانتظار المراجعة';

  @override
  String get physioReviewed => 'راجعها أخصائي العلاج الطبيعي';

  @override
  String get physioReviewedShort => 'تمت المراجعة';

  @override
  String get physioStart => 'ابدأ بالكاميرا';

  @override
  String get physioNoCamera =>
      'دليل الكاميرا غير متاح لهذا التمرين. سجّله يدويًا بالأسفل.';

  @override
  String get physioPrivacy =>
      'يبقى الفيديو على هاتفك. تُرسل الزوايا المقاسة فقط إلى أخصائي العلاج الطبيعي.';

  @override
  String get physioSafety =>
      'دليل مساعد وليس تقييمًا طبيًا. توقف إذا شعرت بألم أو دوخة.';

  @override
  String get physioFacing =>
      'أسند الهاتف في وضع رأسي وابتعد حتى يظهر جسمك في الصورة. قف مواجهًا للكاميرا.';

  @override
  String get physioSideOn =>
      'أسند الهاتف في وضع رأسي وابتعد حتى يظهر جسمك في الصورة. قف أو اجلس بحيث يكون جانبك للكاميرا.';

  @override
  String get physioLog => 'تسجيل الجلسة';

  @override
  String get setsDone => 'المجموعات المنجزة';

  @override
  String get repsDone => 'إجمالي التكرارات المنجزة';

  @override
  String get sets => 'المجموعات';

  @override
  String get reps => 'التكرارات في كل مجموعة';

  @override
  String get painQuestion =>
      'الألم أثناء التمرين، من 0 (لا ألم) إلى 10 (أشد ألم)';

  @override
  String get painStrong =>
      'هذا ألم شديد. توقف عن هذا التمرين وتواصل مع أخصائي العلاج الطبيعي.';

  @override
  String get physioSave => 'حفظ الجلسة';

  @override
  String get physioSaved => 'حُفظت الجلسة لأخصائي العلاج الطبيعي';

  @override
  String get removeCameraResult => 'إزالة نتيجة الكاميرا';

  @override
  String get finish => 'إنهاء';

  @override
  String get pause => 'إيقاف مؤقت';

  @override
  String get resume => 'متابعة';

  @override
  String get switchCamera => 'تبديل الكاميرا';

  @override
  String get sampleMotion => 'حركة توضيحية وليست كاميرتك';

  @override
  String get cueInView => 'ابتعد حتى يظهر جسمك كاملًا في الصورة';

  @override
  String get cueStart => 'اتخذ وضع البداية';

  @override
  String get cueReady => 'جاهز. ابدأ ببطء';

  @override
  String get cueFurther => 'تحرك أكثر قليلًا';

  @override
  String get cueReturn => 'جيد. عُد الآن ببطء';

  @override
  String get cueTooFar => 'تجاوزت الحد. عُد ببطء';

  @override
  String get cueGood => 'تكرار جيد';

  @override
  String get cueShort => 'تحرك أكثر في المرة القادمة';

  @override
  String get cueOver => 'لا تتجاوز الحد في المرة القادمة';

  @override
  String get cueSlower => 'تحرك ببطء أكثر';

  @override
  String get cueSetDone => 'انتهت المجموعة. خذ راحة قصيرة';

  @override
  String get cueAllDone => 'انتهت كل المجموعات. أحسنت!';

  @override
  String get cuePaused => 'متوقف مؤقتًا';

  @override
  String get tabSessions => 'الجلسات';

  @override
  String get tabExercises => 'التمارين';

  @override
  String get commentOptional => 'تعليق (اختياري)';

  @override
  String get confirmReviewed => 'تأكيد المراجعة';

  @override
  String get prescribe => 'وصف تمرين';

  @override
  String get prescribeAction => 'وصف التمرين';

  @override
  String get prescribed => 'تم وصف التمرين';

  @override
  String get prescribeRule => 'وصف التمرين نفسه مرة أخرى يستبدل السابق.';

  @override
  String get patientLabel => 'المريض';

  @override
  String get exerciseLabel => 'التمرين';

  @override
  String get noPatients => 'لا يوجد مرضى بعد.';

  @override
  String get noPrescriptions => 'لم تُوصف تمارين بعد.';

  @override
  String get byHand => 'سُجّلت يدويًا';

  @override
  String get errorPhysioBooking => 'احجز موعد علاج طبيعي أولًا.';

  @override
  String get errorPhysioTherapist => 'هذا متاح لأخصائيي العلاج الطبيعي فقط.';

  @override
  String get errorPhysioPatient => 'ليس لدى هذا المريض زيارة علاج طبيعي بعد.';

  @override
  String get errorPhysioInactive => 'لم يعد هذا التمرين موصوفًا لك.';

  @override
  String get errorPhysioConfirmed => 'تمت مراجعة هذه الجلسة بالفعل.';

  @override
  String get errorCameraDenied =>
      'الكاميرا غير مسموح بها. اسمح بها من إعدادات الهاتف أو سجّل الجلسة يدويًا.';

  @override
  String get errorCamera =>
      'لا يمكن استخدام الكاميرا الآن. يمكنك تسجيل الجلسة يدويًا.';

  @override
  String physioPlan(int sets, int reps) {
    return 'المجموعات: $sets · التكرارات: $reps';
  }

  @override
  String physioDone(int sets, int reps, int pain) {
    return '$sets مجموعات، $reps تكرارات، الألم $pain/10';
  }

  @override
  String physioForm(int percent) {
    return 'أداء جيد في $percent% من التكرارات';
  }

  @override
  String cameraResult(int reps, int good) {
    return 'عدّت الكاميرا $reps تكرارات، منها $good بأداء جيد.';
  }

  @override
  String setOf(int set, int sets) {
    return 'المجموعة $set من $sets';
  }

  @override
  String numberRange(int min, int max) {
    return 'أدخل رقمًا من $min إلى $max.';
  }

  @override
  String physioWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count جلسة للمراجعة',
      few: '$count جلسات للمراجعة',
      two: 'جلستان للمراجعة',
      one: 'جلسة واحدة للمراجعة',
      zero: 'لا توجد جلسات للمراجعة',
    );
    return '$_temp0';
  }

  @override
  String get myFigures => 'أرقامي';

  @override
  String get myFiguresCard => 'زياراتك ومراجعات الذكاء الاصطناعي';

  @override
  String get clinicFigures => 'أرقام العيادة';

  @override
  String get clinicFiguresCard => 'الزيارات والإيرادات وتقرير Power BI';

  @override
  String get visitsToday => 'زيارات اليوم';

  @override
  String get visits => 'الزيارات';

  @override
  String get attended => 'حضروا';

  @override
  String get noShows => 'لم يحضروا';

  @override
  String get cancelledVisits => 'أُلغيت';

  @override
  String get revenue => 'الإيرادات';

  @override
  String get reviewedByMe => 'راجعتها أنت';

  @override
  String get waitingForReview => 'بانتظار المراجعة';

  @override
  String get now => 'الآن';

  @override
  String get visitsPerDay => 'الزيارات يوميًا';

  @override
  String get visitsPerWeek => 'الزيارات أسبوعيًا';

  @override
  String get noVisitsInPeriod => 'لا توجد زيارات في هذه الفترة.';

  @override
  String get showNumbers => 'عرض الأرقام';

  @override
  String get figuresNote =>
      'الأيام حسب تقويم العيادة. تشمل الزيارات الملغاة والتي لم تُغلق بعد.';

  @override
  String get reportTitle => 'تقرير Power BI';

  @override
  String get reportBody => 'افتح التقرير الكامل';

  @override
  String get reportMissing => 'لم يُضبط بعد. أضف رابطه من موقع نبض.';

  @override
  String get refresh => 'تحديث';

  @override
  String get waitingToSend => 'لم تُرسل بعد. ستُرسل عند عودة الاتصال.';

  @override
  String get waitingEmergency =>
      'إذا كانت حالة طارئة فلا تنتظر. اتصل بـ 123 الآن.';

  @override
  String get sendNow => 'إرسال الآن';

  @override
  String get signOutUnsentTitle => 'تسجيل الخروج مع وجود رسائل لم تُرسل؟';

  @override
  String get signOutUnsent => 'ستُحذف رسائلك المنتظرة من هذا الهاتف.';

  @override
  String lastDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count يومًا',
      few: '$count أيام',
    );
    return '$_temp0';
  }

  @override
  String ofExpected(int percent) {
    return '$percent% من المتوقعين';
  }

  @override
  String weekFrom(String day) {
    return 'أسبوع من $day';
  }

  @override
  String visitCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count زيارة',
      few: '$count زيارات',
      two: 'زيارتان',
      one: 'زيارة واحدة',
      zero: 'لا زيارات',
    );
    return '$_temp0';
  }

  @override
  String messagesWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count رسالة تنتظر الإرسال.',
      few: '$count رسائل تنتظر الإرسال.',
      two: 'رسالتان تنتظران الإرسال.',
      one: 'رسالة واحدة تنتظر الإرسال.',
    );
    return '$_temp0';
  }

  @override
  String get skip => 'تخطي';

  @override
  String get next => 'التالي';

  @override
  String get back => 'رجوع';

  @override
  String get getStarted => 'ابدأ الآن';

  @override
  String get welcomeDoctorTitle => 'اختر طبيبك المناسب';

  @override
  String get welcomeDoctorBody => 'اعثر على المتخصص المناسب لحالتك.';

  @override
  String get welcomeBookTitle => 'نظّم مواعيدك';

  @override
  String get welcomeBookBody => 'الحجز مع نبض سهل. صحتك تبدأ من هنا.';

  @override
  String get welcomeCareTitle => 'إجابات راجعها طبيب';

  @override
  String get welcomeCareBody => 'صف أعراضك لنبض AI، ويراجع طبيب كل محادثة.';

  @override
  String get patientLoginLead => 'سجّل الدخول لحجز الأطباء والعناية بصحتك.';

  @override
  String get doctorWelcome => 'مرحبًا دكتور';

  @override
  String get doctorLoginLead => 'سجّل الدخول لمراجعة الحالات ومتابعة مرضاك.';

  @override
  String get doctorAccounts => 'تُنشئ العيادة حسابات الأطباء.';

  @override
  String get setFirstPassword => 'أول مرة؟ عيّن كلمة المرور';

  @override
  String get fillDemo => 'استخدم الحساب التجريبي';

  @override
  String get patientHomeLead => 'كيف تشعر اليوم؟';

  @override
  String get doctorHomeLead => 'هذا ما ينتظرك اليوم.';

  @override
  String get searchDoctors => 'ابحث عن طبيب أو تخصص';

  @override
  String get yourSchedule => 'جدولك';

  @override
  String get seeMore => 'عرض المزيد';

  @override
  String get noUpcoming => 'لا توجد زيارات قادمة.';

  @override
  String get categories => 'التخصصات';

  @override
  String get ourDoctors => 'أطباؤنا';

  @override
  String get book => 'احجز';

  @override
  String get noDoctorsFound => 'لا يوجد أطباء مطابقون لبحثك.';

  @override
  String get navHome => 'الرئيسية';

  @override
  String get navVisits => 'الزيارات';

  @override
  String get navChats => 'المحادثات';

  @override
  String get navReviews => 'المراجعة';

  @override
  String get navAccount => 'حسابي';

  @override
  String get darkMode => 'الوضع الداكن';

  @override
  String get myClinic => 'العيادة';

  @override
  String yearsOfExperience(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'خبرة $count سنة',
      few: 'خبرة $count سنوات',
      two: 'خبرة سنتين',
      one: 'خبرة سنة',
    );
    return '$_temp0';
  }

  @override
  String get notificationsTitle => 'الإشعارات';

  @override
  String get noNotifications => 'لا توجد إشعارات بعد.';

  @override
  String get unread => 'غير مقروء';

  @override
  String get queueTitle => 'متابعة الدور المباشر';

  @override
  String get navQueue => 'الدور';

  @override
  String get queueNone => 'لست في قائمة انتظار اليوم.';

  @override
  String get queueHow =>
      'سجّل وصولك من مواعيدي عند الحضور، بدءًا من ساعة قبل موعدك.';

  @override
  String get queueLive => 'تتحدّث هذه الصفحة تلقائيًا.';

  @override
  String get nowServing => 'يتم الكشف الآن';

  @override
  String get yourTicket => 'رقم تذكرتك';

  @override
  String get queueYourTurn => 'حان دورك الآن. تفضل بالدخول إلى العيادة.';

  @override
  String get queueSkipped =>
      'لم تكن موجودًا عند النداء. من فضلك اسأل الاستقبال.';

  @override
  String get queueDone => 'انتهت زيارتك.';

  @override
  String get checkIn => 'تسجيل الوصول';

  @override
  String get callNext => 'استدعاء المريض التالي';

  @override
  String get finishVisit => 'إنهاء الكشف';

  @override
  String get notHere => 'المريض غير موجود';

  @override
  String get callAgain => 'استدعاء';

  @override
  String get queueNobody => 'لا يوجد مريض معك الآن';

  @override
  String get queueEmpty => 'لا يوجد مرضى في الانتظار.';

  @override
  String get queueStatusWaiting => 'بالانتظار';

  @override
  String get queueStatusNow => 'مع الطبيب';

  @override
  String get queueStatusDone => 'انتهى';

  @override
  String get queueStatusSkipped => 'لم يحضر عند النداء';

  @override
  String get errorQueueEarly => 'يمكنك تسجيل الوصول بدءًا من ساعة قبل موعدك.';

  @override
  String get errorQueueDay => 'يمكن الانضمام إلى الدور لزيارة مؤكدة اليوم فقط.';

  @override
  String get errorQueueBusy => 'أنهِ الكشف الحالي أولًا.';

  @override
  String get errorQueueMoved => 'تغيّر هذا الدور بالفعل.';

  @override
  String queueAhead(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مريضًا قبلك',
      few: '$count مرضى قبلك',
      two: 'مريضان قبلك',
      one: 'مريض واحد قبلك',
      zero: 'أنت التالي',
    );
    return '$_temp0';
  }

  @override
  String queueWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مريضًا في الانتظار',
      few: '$count مرضى في الانتظار',
      two: 'مريضان في الانتظار',
      one: 'مريض واحد في الانتظار',
      zero: 'لا أحد في الانتظار',
    );
    return '$_temp0';
  }

  @override
  String notificationsUnread(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count إشعارًا غير مقروء',
      few: '$count إشعارات غير مقروءة',
      two: 'إشعاران غير مقروءين',
      one: 'إشعار واحد غير مقروء',
    );
    return '$_temp0';
  }

  @override
  String queueCardTitle(int number) {
    return 'أنت في قائمة الانتظار: رقم $number';
  }

  @override
  String queueEntry(int number, String name) {
    return '$number. $name';
  }

  @override
  String get queueToday => 'مرضاك في العيادة اليوم';

  @override
  String get recordsTitle => 'السجل الطبي';

  @override
  String get recordsCard => 'الروشتات ونتائج التحاليل والملفات';

  @override
  String get prescriptionsTab => 'الروشتات';

  @override
  String get filesTab => 'التحاليل والملفات';

  @override
  String get noFiles => 'لا توجد ملفات بعد.';

  @override
  String get labTest => 'تحليل';

  @override
  String get radiology => 'أشعة';

  @override
  String get otherDocument => 'مستند آخر';

  @override
  String get diagnosis => 'التشخيص';

  @override
  String get dosage => 'الجرعة';

  @override
  String get frequency => 'التكرار';

  @override
  String get duration => 'المدة';

  @override
  String get instructions => 'التعليمات';

  @override
  String get requestedTests => 'الفحوصات المطلوبة';

  @override
  String get doctorNotes => 'ملاحظات الطبيب';

  @override
  String get doctorComment => 'تعليق الطبيب';

  @override
  String get fileIsPrivate => 'أنت فقط من يرى هذا الملف.';

  @override
  String fileWaits(String specialty) {
    return 'بانتظار مراجعة الطبيب: $specialty';
  }

  @override
  String get uploadTitle => 'رفع ملف';

  @override
  String get uploadChoose => 'اختر صورة أو ملف PDF';

  @override
  String get uploadLimits => 'تحاليل أو أشعة أو تقارير، بحد أقصى 10 ميجابايت';

  @override
  String get uploadSend => 'رفع';

  @override
  String get uploadDone => 'تم رفع الملف.';

  @override
  String get fileKind => 'نوع الملف';

  @override
  String get whoSees => 'من يمكنه رؤيته';

  @override
  String get onlyMe => 'أنا فقط';

  @override
  String doctorsOf(String specialty) {
    return 'أطباء: $specialty';
  }

  @override
  String get onlyMeHint => 'لن يرى أي طبيب هذا الملف.';

  @override
  String get sharedHint =>
      'يمكن لكل أطباء هذا التخصص فتح الملف وسجلك الطبي، ويمكن لأحدهم كتابة تعليق.';

  @override
  String get noteOptional => 'ملاحظة (اختياري)';

  @override
  String get profileTitle => 'ملفي الشخصي';

  @override
  String get profileSaved => 'تم حفظ الملف الشخصي';

  @override
  String get save => 'حفظ';

  @override
  String get area => 'المنطقة';

  @override
  String get bloodType => 'فصيلة الدم';

  @override
  String get notSet => 'غير محدد';

  @override
  String get allergies => 'الحساسية';

  @override
  String get chronicConditions => 'الأمراض المزمنة';

  @override
  String get separateWithCommas => 'افصل بينها بفواصل';

  @override
  String get entriesTooLong => 'اكتب 50 عنصرًا قصيرًا على الأكثر.';

  @override
  String get insuranceTitle => 'التأمين الطبي';

  @override
  String get insuranceNone => 'لا يوجد تأمين مسجل. تواصل مع العيادة لإضافته.';

  @override
  String get insuranceChange => 'العيادة فقط يمكنها تغيير هذه البيانات.';

  @override
  String get insuranceValid => 'سارٍ';

  @override
  String get insuranceExpired => 'منتهي';

  @override
  String get policyNumber => 'رقم الوثيقة';

  @override
  String get coverage => 'نسبة التغطية';

  @override
  String get validUntil => 'سارٍ حتى';

  @override
  String get noPrescribed => 'لا توجد روشتات بعد. تظهر هنا عندما يرسلها طبيبك.';

  @override
  String get articlesTitle => 'مقالات صحية';

  @override
  String get noArticles => 'لا توجد مقالات بعد.';

  @override
  String get preventiveCare => 'الرعاية الوقائية';

  @override
  String get articleNote => 'للمعلومات العامة فقط، ولا تغني عن زيارة الطبيب.';

  @override
  String get branchesTitle => 'فروعنا';

  @override
  String get branchesCard => 'العناوين والمواعيد وأرقام الهاتف';

  @override
  String get noBranches => 'لا توجد فروع بعد.';

  @override
  String get branchUnavailable => 'غير متاح حاليًا';

  @override
  String get doctorHours => 'مواعيد وجود الأطباء';

  @override
  String get callBranch => 'اتصال';

  @override
  String get directions => 'الاتجاهات';

  @override
  String get whatsAppHello => 'مرحبًا، أود الاستفسار عن موعد.';

  @override
  String get linkFailed => 'تعذّر فتح الرابط.';

  @override
  String get patientsTitle => 'مرضاي';

  @override
  String get patientsCard => 'السجلات والروشتات والملفات المرسلة';

  @override
  String get noPatientFound => 'لا يوجد مريض بهذا الاسم.';

  @override
  String get patientRecord => 'سجل المريض';

  @override
  String get openRecord => 'فتح السجل';

  @override
  String get writePrescription => 'كتابة روشتة';

  @override
  String get noConditions => 'لا توجد حساسية أو أمراض مزمنة مسجلة';

  @override
  String get noPatientPrescriptions => 'لا توجد روشتات في تخصصك بعد.';

  @override
  String get noPatientFiles => 'لا توجد ملفات مرسلة إلى تخصصك.';

  @override
  String get commentForPatient => 'تعليق للمريض';

  @override
  String get sendComment => 'إرسال التعليق';

  @override
  String get medicationName => 'اسم الدواء';

  @override
  String get addMedication => 'إضافة دواء آخر';

  @override
  String get removeMedication => 'حذف هذا الدواء';

  @override
  String get durationOptional => 'المدة (اختياري)';

  @override
  String get instructionsOptional => 'التعليمات (اختياري)';

  @override
  String get notesOptional => 'ملاحظات للمريض (اختياري)';

  @override
  String get testName => 'اسم الفحص';

  @override
  String get addTest => 'إضافة الفحص';

  @override
  String get removeTest => 'حذف الفحص';

  @override
  String get fieldNeeded => 'املأ هذا الحقل.';

  @override
  String get prescriptionEmpty => 'أضف دواءً أو فحصًا.';

  @override
  String get prescriptionFinal =>
      'سيراها المريض فورًا، ولا يمكن تعديلها من التطبيق.';

  @override
  String get prescriptionUnsure =>
      'ربما أُرسلت بالفعل. راجع سجل المريض قبل إرسالها مرة أخرى.';

  @override
  String get sendPrescription => 'إرسال إلى المريض';

  @override
  String get discardQuestion => 'هل تريد الخروج دون حفظ ما كتبته؟';

  @override
  String get discard => 'خروج';

  @override
  String get keepWriting => 'متابعة الكتابة';

  @override
  String get myArticles => 'مقالاتي';

  @override
  String get myArticlesCard => 'اكتب مقالات صحية للمرضى';

  @override
  String get noArticlesYours => 'لم تنشر أي مقالات بعد.';

  @override
  String get writeArticle => 'كتابة مقال';

  @override
  String get editArticle => 'تعديل المقال';

  @override
  String get deleteArticle => 'حذف المقال';

  @override
  String get deleteArticleQuestion => 'هل تريد حذف هذا المقال؟';

  @override
  String get deleteArticleBody =>
      'لن يراه المرضى بعد ذلك، ولا يمكن التراجع عن الحذف.';

  @override
  String get articleLanguages =>
      'اكتب بالعربية أو الإنجليزية أو كلتيهما. يمكن لكل زوار العيادة قراءته.';

  @override
  String get articleTopic => 'الموضوع';

  @override
  String get titleArabic => 'العنوان بالعربية';

  @override
  String get bodyArabic => 'النص بالعربية';

  @override
  String get titleEnglish => 'العنوان بالإنجليزية';

  @override
  String get bodyEnglish => 'النص بالإنجليزية';

  @override
  String get chooseCover => 'اختيار صورة الغلاف';

  @override
  String get publish => 'نشر';

  @override
  String get articlePublished => 'تم نشر مقالك.';

  @override
  String get errorCoverSize => 'يجب ألا تتجاوز صورة الغلاف 1 ميجابايت.';

  @override
  String patientNote(String note) {
    return 'ملاحظة المريض: $note';
  }

  @override
  String prescriptionSent(String name) {
    return 'أُرسلت الروشتة إلى $name.';
  }

  @override
  String sendPrescriptionQuestion(String name) {
    return 'هل تريد إرسال هذه الروشتة إلى $name؟';
  }

  @override
  String medicationNumber(int number) {
    return 'الدواء $number';
  }

  @override
  String morePatients(int shown, int total) {
    return 'يظهر $shown من $total. ابحث بالاسم للوصول إلى الباقي.';
  }

  @override
  String ageYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count سنة',
      many: '$count سنة',
      few: '$count سنوات',
      two: 'سنتان',
      one: 'سنة واحدة',
      zero: 'أقل من سنة',
    );
    return '$_temp0';
  }

  @override
  String get careDermatology => 'الجلدية';

  @override
  String get careOrthopedics => 'العظام';

  @override
  String get carePhysio => 'العلاج الطبيعي';

  @override
  String get careEnt => 'الأنف والأذن والحنجرة';

  @override
  String get careInternal => 'باطنة عامة';

  @override
  String get careLabs => 'التحاليل والأشعة';

  @override
  String get askDermatology => 'الجلد والشعر';

  @override
  String get askOrthopedics => 'العظام والمفاصل';

  @override
  String get askInternal => 'الصحة العامة';

  @override
  String get askEnt => 'الجيوب الأنفية والسمع';

  @override
  String get checkLabs => 'فحص تحاليلك';

  @override
  String get yourExercises => 'تمارينك';

  @override
  String get askTitle => 'اسأل عن مرضك';

  @override
  String get askLead => 'اختر التخصص. يمكنك الكتابة أو إرسال رسالة صوتية.';

  @override
  String get consentFirst => 'ضع علامة في هذا المربع أولًا، ثم اختر التخصص.';

  @override
  String get unavailableNow => 'غير متاح الآن';

  @override
  String get workspaceLead => 'مساحة تمارين بالكاميرا وليست محادثة.';

  @override
  String get workspaceTile => 'كاميرا مباشرة ومؤقت وعداد تكرارات';

  @override
  String get scanLabTitle => 'فحص الأشعة والتحاليل';

  @override
  String get scanLabLead => 'أداتان منفصلتان: واحدة للأشعة وأخرى للتحاليل.';

  @override
  String get radiologyTitle => 'فحص الأشعة';

  @override
  String get radiologyTile => 'أشعة سينية أو مقطعية أو رنين أو موجات صوتية';

  @override
  String get labResultsTitle => 'فحص التحاليل';

  @override
  String get labResultsTile => 'ارفع التقرير أو اكتب القيم';

  @override
  String get voiceRecord => 'تسجيل رسالة صوتية';

  @override
  String get voiceRecording => 'جارٍ تسجيل رسالة صوتية';

  @override
  String get voiceDiscard => 'حذف التسجيل';

  @override
  String get voiceSend => 'إيقاف وإرسال';

  @override
  String get voiceReady => 'جاهز للإرسال';

  @override
  String get voicePlay => 'تشغيل الرسالة الصوتية';

  @override
  String get voicePause => 'إيقاف الرسالة الصوتية مؤقتًا';

  @override
  String get voicePosition => 'موضع التشغيل';

  @override
  String get errorMicDenied =>
      'لا يمكن لنبض استخدام الميكروفون. اسمح به هنا، أو من إعدادات الهاتف إذا كان محظورًا.';

  @override
  String get errorMic =>
      'لا يمكن استخدام الميكروفون الآن. ربما يستخدمه تطبيق آخر.';

  @override
  String get errorVoiceShort => 'التسجيل قصير جدًا. سجّل لمدة ثانية على الأقل.';

  @override
  String get errorVoicePlay =>
      'لا يمكن تشغيل هذه الرسالة الصوتية على هذا الهاتف.';

  @override
  String get openSettings => 'فتح الإعدادات';

  @override
  String get closeLabel => 'إغلاق';

  @override
  String get cameraLive => 'الكاميرا المباشرة';

  @override
  String get cameraIntro => 'شغّل الكاميرا لترى نفسك أثناء التمرين.';

  @override
  String get cameraStart => 'تشغيل الكاميرا';

  @override
  String get cameraStop => 'إيقاف الكاميرا';

  @override
  String get cameraPrivate =>
      'تبقى الصورة على هذا الهاتف. لا يتم تسجيل أو إرسال أي شيء.';

  @override
  String get workspaceCameraDenied =>
      'لا يمكن لنبض استخدام الكاميرا. اسمح بها هنا، أو من إعدادات الهاتف إذا كانت محظورة. يمكنك مواصلة التمرين باستخدام المؤقت والعداد.';

  @override
  String get workspaceCameraError =>
      'لا يمكن استخدام الكاميرا الآن. يمكنك مواصلة التمرين باستخدام المؤقت والعداد.';

  @override
  String get countYourself =>
      'العد التلقائي غير متصل هنا بعد، لذلك احسب التكرارات بنفسك.';

  @override
  String get chooseExercises => 'اختر تمارينك';

  @override
  String get chooseExerciseFirst => 'اختر تمرينًا من الأسفل ليظهر هنا.';

  @override
  String get exerciseSafety =>
      'تمارين عامة وليست خطة علاج. توقف إذا شعرت بألم أو دوخة، واستشر طبيبك أولًا بعد أي إصابة أو جراحة.';

  @override
  String get areaKnee => 'الركبة';

  @override
  String get areaShoulder => 'الكتف';

  @override
  String get areaLowerBack => 'أسفل الظهر';

  @override
  String get areaNeck => 'الرقبة';

  @override
  String get areaPosture => 'وضعية الجسم';

  @override
  String exerciseAmount(int sets, int reps) {
    return 'المجموعات: $sets · التكرارات: $reps';
  }

  @override
  String exerciseHold(int seconds) {
    return 'ثبات $seconds ث';
  }

  @override
  String exerciseMinutes(int minutes) {
    return 'حوالي $minutes د';
  }

  @override
  String get countRep => 'احسب تكرارًا';

  @override
  String get startTimer => 'تشغيل المؤقت';

  @override
  String get resetSession => 'ابدأ من جديد';

  @override
  String get repsLabel => 'التكرارات';

  @override
  String get timeLabel => 'الوقت';

  @override
  String get exerciseDone => 'أحسنت. لقد أنهيت هذا التمرين.';

  @override
  String get selectedLabel => 'مختار';

  @override
  String get scanType => 'نوع الأشعة';

  @override
  String get scanXray => 'أشعة سينية';

  @override
  String get scanCt => 'أشعة مقطعية';

  @override
  String get scanMri => 'رنين مغناطيسي';

  @override
  String get scanUltrasound => 'موجات صوتية';

  @override
  String get radiologyLead =>
      'اختر نوع الأشعة، وأضف الصورة، ثم أرسلها إلى الطبيب.';

  @override
  String get addScan => 'التقط صورة أو اختر ملفًا';

  @override
  String get changeFile => 'تغيير الملف';

  @override
  String get analyzeAi => 'حلل بالذكاء الاصطناعي';

  @override
  String get aiFindings => 'ملاحظات الذكاء الاصطناعي';

  @override
  String get findingsLabel => 'الملاحظات';

  @override
  String get plainSummary => 'الملخص';

  @override
  String get nextStep => 'الخطوة التالية';

  @override
  String get flagNormal => 'طبيعي';

  @override
  String get flagAttention => 'يحتاج إلى انتباه';

  @override
  String get flagUnclear => 'غير واضح';

  @override
  String get flagLow => 'منخفض';

  @override
  String get flagHigh => 'مرتفع';

  @override
  String get flagNoRange => 'لا يوجد معدل';

  @override
  String get scanNotConnected =>
      'قراءة الذكاء الاصطناعي غير متصلة بعد، لذلك لم يُجرَ أي تحليل. أرسل الملف إلى الطبيب بدلًا من ذلك.';

  @override
  String get showSample => 'عرض نموذج تقرير';

  @override
  String get hideSample => 'إخفاء النموذج';

  @override
  String get sampleOnly => 'نموذج فقط. هذه ليست نتيجتك ولم تُستخرج من أي أشعة.';

  @override
  String get reviewSpecialty => 'أي تخصص يراجع الملف؟';

  @override
  String get sendToDoctor => 'إرسال إلى الطبيب';

  @override
  String get sentToDoctor =>
      'تم الإرسال للطبيب للمراجعة. سيظهر تعليق الطبيب في سجلك الطبي.';

  @override
  String get labResultsLead =>
      'ارفع التقرير ليراجعه الطبيب، أو اكتب القيم لمقارنتها بمعدلاتها.';

  @override
  String get uploadReport => 'رفع تقرير';

  @override
  String get typeValues => 'كتابة القيم';

  @override
  String get readReport => 'اقرأ التقرير';

  @override
  String get labNotConnected =>
      'القراءة التلقائية للتقارير غير متصلة بعد. اكتب القيم بنفسك، أو أرسل الملف إلى الطبيب.';

  @override
  String get testLabel => 'الفحص';

  @override
  String get yourResult => 'نتيجتك';

  @override
  String get rangeFrom => 'المعدل من';

  @override
  String get rangeTo => 'المعدل إلى';

  @override
  String rangeLabel(String range) {
    return 'المعدل: $range';
  }

  @override
  String get rangesDiffer =>
      'تختلف المعدلات بين المعامل. عدّلها لتطابق المعدلات المكتوبة في تقريرك.';

  @override
  String get addResult => 'إضافة نتيجة';

  @override
  String get enterNumber => 'أدخل رقمًا';

  @override
  String get yourResults => 'نتائجك';

  @override
  String get noResults => 'لا توجد نتائج بعد. أضف نتيجة لمقارنتها بمعدلها.';

  @override
  String removeResult(String name) {
    return 'حذف $name';
  }

  @override
  String get plainWords => 'بكلمات بسيطة';

  @override
  String outsideRange(int count, int total) {
    return 'خارج المعدل: $count من إجمالي $total.';
  }

  @override
  String get allInRange => 'لا توجد نتيجة أعلى أو أقل من معدلها.';

  @override
  String get aboveRange => 'أعلى من المعدل';

  @override
  String get belowRange => 'أقل من المعدل';

  @override
  String get notDiagnosis =>
      'هذه مقارنة للأرقام بمعدلاتها فقط وليست تشخيصًا، لذلك ناقش نتائجك مع الطبيب.';

  @override
  String get valuesNotSaved =>
      'القيم التي تكتبها تبقى في هذه الصفحة ولا يتم حفظها.';

  @override
  String get badgeRange => 'مقارنة بالمعدل';
}
