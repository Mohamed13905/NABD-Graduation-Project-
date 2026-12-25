import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of L10n
/// returned by `L10n.of(context)`.
///
/// Applications need to include `L10n.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: L10n.localizationsDelegates,
///   supportedLocales: L10n.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the L10n.supportedLocales
/// property.
abstract class L10n {
  L10n(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static L10n of(BuildContext context) {
    return Localizations.of<L10n>(context, L10n)!;
  }

  static const LocalizationsDelegate<L10n> delegate = _L10nDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'NABD'**
  String get appName;

  /// No description provided for @switchLanguage.
  ///
  /// In en, this message translates to:
  /// **'التحويل إلى العربية'**
  String get switchLanguage;

  /// No description provided for @useLightMode.
  ///
  /// In en, this message translates to:
  /// **'Use light mode'**
  String get useLightMode;

  /// No description provided for @useDarkMode.
  ///
  /// In en, this message translates to:
  /// **'Use dark mode'**
  String get useDarkMode;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @errorOffline.
  ///
  /// In en, this message translates to:
  /// **'Could not reach the server. Check your connection and try again.'**
  String get errorOffline;

  /// No description provided for @errorTimeout.
  ///
  /// In en, this message translates to:
  /// **'The server took too long to answer. Try again.'**
  String get errorTimeout;

  /// No description provided for @errorUnauthorized.
  ///
  /// In en, this message translates to:
  /// **'Your session has ended. Sign in again.'**
  String get errorUnauthorized;

  /// No description provided for @errorForbidden.
  ///
  /// In en, this message translates to:
  /// **'You do not have access to this.'**
  String get errorForbidden;

  /// No description provided for @errorNotFound.
  ///
  /// In en, this message translates to:
  /// **'This was not found.'**
  String get errorNotFound;

  /// No description provided for @errorConflict.
  ///
  /// In en, this message translates to:
  /// **'Something changed in the meantime. Reload and try again.'**
  String get errorConflict;

  /// No description provided for @errorValidation.
  ///
  /// In en, this message translates to:
  /// **'Check what you entered and try again.'**
  String get errorValidation;

  /// No description provided for @errorRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many requests. Wait a minute and try again.'**
  String get errorRateLimited;

  /// No description provided for @errorUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The service is not available now. Try again later.'**
  String get errorUnavailable;

  /// No description provided for @errorUnexpected.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Try again.'**
  String get errorUnexpected;

  /// No description provided for @startupFailed.
  ///
  /// In en, this message translates to:
  /// **'The app could not start.'**
  String get startupFailed;

  /// No description provided for @menu.
  ///
  /// In en, this message translates to:
  /// **'Menu'**
  String get menu;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @errorBadLogin.
  ///
  /// In en, this message translates to:
  /// **'The email or password is incorrect, or there were too many attempts. Wait 15 minutes or reset your password.'**
  String get errorBadLogin;

  /// No description provided for @errorBadCode.
  ///
  /// In en, this message translates to:
  /// **'The code is incorrect or has expired.'**
  String get errorBadCode;

  /// No description provided for @errorUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'This email is not confirmed yet. Create the account again with the same email to get a new code.'**
  String get errorUnconfirmed;

  /// No description provided for @errorInactive.
  ///
  /// In en, this message translates to:
  /// **'This account is not active. Contact the clinic.'**
  String get errorInactive;

  /// No description provided for @errorClinicNotFound.
  ///
  /// In en, this message translates to:
  /// **'There is no active clinic with this code.'**
  String get errorClinicNotFound;

  /// No description provided for @chooseClinic.
  ///
  /// In en, this message translates to:
  /// **'Choose your clinic'**
  String get chooseClinic;

  /// No description provided for @chooseClinicLead.
  ///
  /// In en, this message translates to:
  /// **'Enter the code your clinic gave you, or continue with the clinic below.'**
  String get chooseClinicLead;

  /// No description provided for @clinicCode.
  ///
  /// In en, this message translates to:
  /// **'Clinic code'**
  String get clinicCode;

  /// No description provided for @clinicCodeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Use lowercase English letters, digits, dashes or underscores'**
  String get clinicCodeInvalid;

  /// No description provided for @findClinic.
  ///
  /// In en, this message translates to:
  /// **'Find clinic'**
  String get findClinic;

  /// No description provided for @changeClinic.
  ///
  /// In en, this message translates to:
  /// **'Change clinic'**
  String get changeClinic;

  /// No description provided for @welcomeBack.
  ///
  /// In en, this message translates to:
  /// **'Welcome back!'**
  String get welcomeBack;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email address'**
  String get email;

  /// No description provided for @emailInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address'**
  String get emailInvalid;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @passwordRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter your password'**
  String get passwordRequired;

  /// No description provided for @passwordWeak.
  ///
  /// In en, this message translates to:
  /// **'Use at least 8 characters, with a letter and a number'**
  String get passwordWeak;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get forgotPassword;

  /// No description provided for @noAccount.
  ///
  /// In en, this message translates to:
  /// **'Don’t have an account?'**
  String get noAccount;

  /// No description provided for @haveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account?'**
  String get haveAccount;

  /// No description provided for @createAccount.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get createAccount;

  /// No description provided for @registerLead.
  ///
  /// In en, this message translates to:
  /// **'Register as a patient to continue'**
  String get registerLead;

  /// No description provided for @fullName.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get fullName;

  /// No description provided for @fullNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Full name is required'**
  String get fullNameRequired;

  /// No description provided for @gender.
  ///
  /// In en, this message translates to:
  /// **'Gender'**
  String get gender;

  /// No description provided for @male.
  ///
  /// In en, this message translates to:
  /// **'Male'**
  String get male;

  /// No description provided for @female.
  ///
  /// In en, this message translates to:
  /// **'Female'**
  String get female;

  /// No description provided for @genderRequired.
  ///
  /// In en, this message translates to:
  /// **'Select gender'**
  String get genderRequired;

  /// No description provided for @dateOfBirth.
  ///
  /// In en, this message translates to:
  /// **'Date of birth'**
  String get dateOfBirth;

  /// No description provided for @dateOfBirthRequired.
  ///
  /// In en, this message translates to:
  /// **'Date of birth is required'**
  String get dateOfBirthRequired;

  /// No description provided for @confirmEmail.
  ///
  /// In en, this message translates to:
  /// **'Confirm your email'**
  String get confirmEmail;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @changeEmail.
  ///
  /// In en, this message translates to:
  /// **'Change email'**
  String get changeEmail;

  /// No description provided for @code.
  ///
  /// In en, this message translates to:
  /// **'6-digit code'**
  String get code;

  /// No description provided for @sendNewCode.
  ///
  /// In en, this message translates to:
  /// **'Send a new code'**
  String get sendNewCode;

  /// No description provided for @resetPassword.
  ///
  /// In en, this message translates to:
  /// **'Reset your password'**
  String get resetPassword;

  /// No description provided for @resetLead.
  ///
  /// In en, this message translates to:
  /// **'Enter your email and we’ll send you a code.'**
  String get resetLead;

  /// No description provided for @sendCode.
  ///
  /// In en, this message translates to:
  /// **'Send code'**
  String get sendCode;

  /// No description provided for @newPassword.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get newPassword;

  /// No description provided for @changePassword.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get changePassword;

  /// No description provided for @passwordChanged.
  ///
  /// In en, this message translates to:
  /// **'Password changed. Sign in with the new one.'**
  String get passwordChanged;

  /// No description provided for @yourSpecialties.
  ///
  /// In en, this message translates to:
  /// **'Your specialties'**
  String get yourSpecialties;

  /// No description provided for @staffTitle.
  ///
  /// In en, this message translates to:
  /// **'Use the NABD website'**
  String get staffTitle;

  /// No description provided for @staffBody.
  ///
  /// In en, this message translates to:
  /// **'Manage the clinic from the website. Here you can follow its figures.'**
  String get staffBody;

  /// No description provided for @codeSentTo.
  ///
  /// In en, this message translates to:
  /// **'Enter the code we sent to {email}. It expires in 10 minutes.'**
  String codeSentTo(String email);

  /// No description provided for @resetSentTo.
  ///
  /// In en, this message translates to:
  /// **'If an account exists for {email}, we sent it a code.'**
  String resetSentTo(String email);

  /// No description provided for @sendNewCodeIn.
  ///
  /// In en, this message translates to:
  /// **'Send a new code in {seconds} s'**
  String sendNewCodeIn(int seconds);

  /// No description provided for @continueWith.
  ///
  /// In en, this message translates to:
  /// **'Continue with {clinic}'**
  String continueWith(String clinic);

  /// No description provided for @hello.
  ///
  /// In en, this message translates to:
  /// **'Hello, {name}'**
  String hello(String name);

  /// No description provided for @demoCode.
  ///
  /// In en, this message translates to:
  /// **'Demo data sends no email. Use {code}.'**
  String demoCode(String code);

  /// No description provided for @triageTitle.
  ///
  /// In en, this message translates to:
  /// **'NABD AI'**
  String get triageTitle;

  /// No description provided for @triageCard.
  ///
  /// In en, this message translates to:
  /// **'Describe your symptoms. A doctor reviews every conversation.'**
  String get triageCard;

  /// No description provided for @newConversation.
  ///
  /// In en, this message translates to:
  /// **'New conversation'**
  String get newConversation;

  /// No description provided for @previousChats.
  ///
  /// In en, this message translates to:
  /// **'Previous chats'**
  String get previousChats;

  /// No description provided for @noConversations.
  ///
  /// In en, this message translates to:
  /// **'No conversations yet'**
  String get noConversations;

  /// No description provided for @specialtyFixed.
  ///
  /// In en, this message translates to:
  /// **'The specialty stays the same for the whole conversation.'**
  String get specialtyFixed;

  /// No description provided for @triageConsent.
  ///
  /// In en, this message translates to:
  /// **'I agree that an AI service processes my messages, and that a doctor reviews them.'**
  String get triageConsent;

  /// No description provided for @emergencyBar.
  ///
  /// In en, this message translates to:
  /// **'Emergency? Call 123 now. This assistant does not diagnose.'**
  String get emergencyBar;

  /// No description provided for @emergencyTitle.
  ///
  /// In en, this message translates to:
  /// **'Warning signs found'**
  String get emergencyTitle;

  /// No description provided for @emergencyBody.
  ///
  /// In en, this message translates to:
  /// **'Call 123 or go to the nearest emergency room now. Do not wait for the doctor’s reply. Our medical team has been alerted.'**
  String get emergencyBody;

  /// No description provided for @call123.
  ///
  /// In en, this message translates to:
  /// **'Call 123'**
  String get call123;

  /// No description provided for @callClinic.
  ///
  /// In en, this message translates to:
  /// **'Call the clinic'**
  String get callClinic;

  /// No description provided for @understood.
  ///
  /// In en, this message translates to:
  /// **'I understand'**
  String get understood;

  /// No description provided for @chatStopped.
  ///
  /// In en, this message translates to:
  /// **'This chat has stopped because of a possible emergency.'**
  String get chatStopped;

  /// No description provided for @askAi.
  ///
  /// In en, this message translates to:
  /// **'Describe your symptoms…'**
  String get askAi;

  /// No description provided for @send.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get send;

  /// No description provided for @attach.
  ///
  /// In en, this message translates to:
  /// **'Attach a file'**
  String get attach;

  /// No description provided for @removeFile.
  ///
  /// In en, this message translates to:
  /// **'Remove file'**
  String get removeFile;

  /// No description provided for @takePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get takePhoto;

  /// No description provided for @choosePhoto.
  ///
  /// In en, this message translates to:
  /// **'Choose a photo'**
  String get choosePhoto;

  /// No description provided for @choosePdf.
  ///
  /// In en, this message translates to:
  /// **'Choose a PDF'**
  String get choosePdf;

  /// No description provided for @aiThinking.
  ///
  /// In en, this message translates to:
  /// **'NABD AI is writing. This can take up to a minute.'**
  String get aiThinking;

  /// No description provided for @aiMissed.
  ///
  /// In en, this message translates to:
  /// **'Your message was saved, but NABD AI did not answer. Try again, keep writing or end the conversation.'**
  String get aiMissed;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @aiDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'AI can make mistakes and never replaces a doctor.'**
  String get aiDisclaimer;

  /// No description provided for @assessmentReady.
  ///
  /// In en, this message translates to:
  /// **'A preliminary assessment is ready for the doctor. End the conversation to send it for review.'**
  String get assessmentReady;

  /// No description provided for @otherSpecialty.
  ///
  /// In en, this message translates to:
  /// **'Choose another specialty'**
  String get otherSpecialty;

  /// No description provided for @endConversation.
  ///
  /// In en, this message translates to:
  /// **'End conversation'**
  String get endConversation;

  /// No description provided for @endQuestion.
  ///
  /// In en, this message translates to:
  /// **'End this conversation?'**
  String get endQuestion;

  /// No description provided for @endBody.
  ///
  /// In en, this message translates to:
  /// **'You will not be able to send more messages. It will be sent to a doctor for review and stay in your previous chats.'**
  String get endBody;

  /// No description provided for @keepChatting.
  ///
  /// In en, this message translates to:
  /// **'Keep chatting'**
  String get keepChatting;

  /// No description provided for @endedTitle.
  ///
  /// In en, this message translates to:
  /// **'This conversation has ended and was sent for medical review.'**
  String get endedTitle;

  /// No description provided for @endedBody.
  ///
  /// In en, this message translates to:
  /// **'A doctor will review it. You will see the result here.'**
  String get endedBody;

  /// No description provided for @quickChestPain.
  ///
  /// In en, this message translates to:
  /// **'Chest pain'**
  String get quickChestPain;

  /// No description provided for @quickHeadache.
  ///
  /// In en, this message translates to:
  /// **'Headache'**
  String get quickHeadache;

  /// No description provided for @quickSince.
  ///
  /// In en, this message translates to:
  /// **'Since 3 days'**
  String get quickSince;

  /// No description provided for @quickNoAllergies.
  ///
  /// In en, this message translates to:
  /// **'No allergies'**
  String get quickNoAllergies;

  /// No description provided for @statusInProgress.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get statusInProgress;

  /// No description provided for @statusPending.
  ///
  /// In en, this message translates to:
  /// **'Awaiting doctor review'**
  String get statusPending;

  /// No description provided for @statusConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed by doctor'**
  String get statusConfirmed;

  /// No description provided for @statusEdited.
  ///
  /// In en, this message translates to:
  /// **'Edited by doctor'**
  String get statusEdited;

  /// No description provided for @statusRequired.
  ///
  /// In en, this message translates to:
  /// **'Appointment required'**
  String get statusRequired;

  /// No description provided for @statusAppointmentPending.
  ///
  /// In en, this message translates to:
  /// **'Appointment pending'**
  String get statusAppointmentPending;

  /// No description provided for @statusAppointmentConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Appointment confirmed'**
  String get statusAppointmentConfirmed;

  /// No description provided for @doctorReview.
  ///
  /// In en, this message translates to:
  /// **'Doctor’s review'**
  String get doctorReview;

  /// No description provided for @doctorResponse.
  ///
  /// In en, this message translates to:
  /// **'Doctor’s response'**
  String get doctorResponse;

  /// No description provided for @confirmedResponse.
  ///
  /// In en, this message translates to:
  /// **'Response confirmed by the doctor'**
  String get confirmedResponse;

  /// No description provided for @noticeConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Your conversation has been reviewed by the doctor. The doctor has confirmed the information and guidance provided by NABD AI.'**
  String get noticeConfirmed;

  /// No description provided for @noticeEdited.
  ///
  /// In en, this message translates to:
  /// **'Your conversation has been reviewed by the doctor. Please find the doctor\'s updated response below.'**
  String get noticeEdited;

  /// No description provided for @noticeRequired.
  ///
  /// In en, this message translates to:
  /// **'After reviewing your conversation, the doctor recommends scheduling an appointment to evaluate your condition.'**
  String get noticeRequired;

  /// No description provided for @noticePending.
  ///
  /// In en, this message translates to:
  /// **'Your appointment request was received. It is confirmed once the clinic confirms availability and payment.'**
  String get noticePending;

  /// No description provided for @noticeAppointment.
  ///
  /// In en, this message translates to:
  /// **'Your appointment is confirmed.'**
  String get noticeAppointment;

  /// No description provided for @errorEnded.
  ///
  /// In en, this message translates to:
  /// **'This conversation has ended. Start a new one.'**
  String get errorEnded;

  /// No description provided for @errorAiUnavailable.
  ///
  /// In en, this message translates to:
  /// **'AI chat is not available for this specialty.'**
  String get errorAiUnavailable;

  /// No description provided for @errorFileType.
  ///
  /// In en, this message translates to:
  /// **'Choose a JPG, PNG or WebP image, or a PDF file.'**
  String get errorFileType;

  /// No description provided for @errorFileSize.
  ///
  /// In en, this message translates to:
  /// **'The file must be at most 10 MB.'**
  String get errorFileSize;

  /// No description provided for @errorPicker.
  ///
  /// In en, this message translates to:
  /// **'Could not open the file. Check the app’s permissions.'**
  String get errorPicker;

  /// No description provided for @dutyOpen.
  ///
  /// In en, this message translates to:
  /// **'{specialty} is open now, until {time}. Still call 123 first.'**
  String dutyOpen(String specialty, String time);

  /// No description provided for @dutyClosed.
  ///
  /// In en, this message translates to:
  /// **'{specialty} is closed now and opens on {day} at {time}. Do not wait for it.'**
  String dutyClosed(String specialty, String day, String time);

  /// No description provided for @dutyNone.
  ///
  /// In en, this message translates to:
  /// **'No working hours are listed for {specialty}. Do not wait for it.'**
  String dutyNone(String specialty);

  /// No description provided for @reviewsTitle.
  ///
  /// In en, this message translates to:
  /// **'AI Review'**
  String get reviewsTitle;

  /// No description provided for @reviewsCard.
  ///
  /// In en, this message translates to:
  /// **'Conversations waiting for your decision'**
  String get reviewsCard;

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @reviewsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing to review.'**
  String get reviewsEmpty;

  /// No description provided for @reviewsInProgress.
  ///
  /// In en, this message translates to:
  /// **'Chats in progress are private. They appear here once the patient ends them.'**
  String get reviewsInProgress;

  /// No description provided for @tabSummary.
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get tabSummary;

  /// No description provided for @tabTranscript.
  ///
  /// In en, this message translates to:
  /// **'Transcript'**
  String get tabTranscript;

  /// No description provided for @urgencyUrgent.
  ///
  /// In en, this message translates to:
  /// **'Urgent'**
  String get urgencyUrgent;

  /// No description provided for @urgencyEmergency.
  ///
  /// In en, this message translates to:
  /// **'Emergency'**
  String get urgencyEmergency;

  /// No description provided for @warningSigns.
  ///
  /// In en, this message translates to:
  /// **'Warning signs and risk indicators'**
  String get warningSigns;

  /// No description provided for @emergencyWaiting.
  ///
  /// In en, this message translates to:
  /// **'The patient was told to call 123. If nobody confirms within five minutes, the admins are alerted again.'**
  String get emergencyWaiting;

  /// No description provided for @acknowledge.
  ///
  /// In en, this message translates to:
  /// **'I have seen this'**
  String get acknowledge;

  /// No description provided for @acknowledged.
  ///
  /// In en, this message translates to:
  /// **'A staff member has seen this emergency.'**
  String get acknowledged;

  /// No description provided for @aiWritten.
  ///
  /// In en, this message translates to:
  /// **'Written by AI. Check it against the transcript.'**
  String get aiWritten;

  /// No description provided for @summaryMissing.
  ///
  /// In en, this message translates to:
  /// **'The AI summary is not ready. Pull down to check again, or decide from the transcript.'**
  String get summaryMissing;

  /// No description provided for @aiSummary.
  ///
  /// In en, this message translates to:
  /// **'AI summary'**
  String get aiSummary;

  /// No description provided for @aiAssessment.
  ///
  /// In en, this message translates to:
  /// **'AI preliminary assessment'**
  String get aiAssessment;

  /// No description provided for @symptoms.
  ///
  /// In en, this message translates to:
  /// **'Symptoms'**
  String get symptoms;

  /// No description provided for @medicalHistory.
  ///
  /// In en, this message translates to:
  /// **'Medical history'**
  String get medicalHistory;

  /// No description provided for @patientAnswers.
  ///
  /// In en, this message translates to:
  /// **'Patient’s answers'**
  String get patientAnswers;

  /// No description provided for @measurements.
  ///
  /// In en, this message translates to:
  /// **'Measurements'**
  String get measurements;

  /// No description provided for @recommendations.
  ///
  /// In en, this message translates to:
  /// **'AI recommendations'**
  String get recommendations;

  /// No description provided for @aiResponse.
  ///
  /// In en, this message translates to:
  /// **'Original AI response (for the patient)'**
  String get aiResponse;

  /// No description provided for @sources.
  ///
  /// In en, this message translates to:
  /// **'Sources'**
  String get sources;

  /// No description provided for @patient.
  ///
  /// In en, this message translates to:
  /// **'Patient'**
  String get patient;

  /// No description provided for @hiddenFromPatient.
  ///
  /// In en, this message translates to:
  /// **'Assessment, hidden from the patient'**
  String get hiddenFromPatient;

  /// No description provided for @doctorDecision.
  ///
  /// In en, this message translates to:
  /// **'Doctor decision'**
  String get doctorDecision;

  /// No description provided for @decidedConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirmed the AI response'**
  String get decidedConfirm;

  /// No description provided for @decidedEdit.
  ///
  /// In en, this message translates to:
  /// **'Edited the AI response'**
  String get decidedEdit;

  /// No description provided for @decidedAppointment.
  ///
  /// In en, this message translates to:
  /// **'Requested an appointment'**
  String get decidedAppointment;

  /// No description provided for @decidedByYou.
  ///
  /// In en, this message translates to:
  /// **'By you'**
  String get decidedByYou;

  /// No description provided for @decidedByOther.
  ///
  /// In en, this message translates to:
  /// **'By another doctor'**
  String get decidedByOther;

  /// No description provided for @reasonStaffOnly.
  ///
  /// In en, this message translates to:
  /// **'Reason for the appointment (staff only)'**
  String get reasonStaffOnly;

  /// No description provided for @editedResponse.
  ///
  /// In en, this message translates to:
  /// **'Doctor’s response, sent to the patient'**
  String get editedResponse;

  /// No description provided for @actionConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm AI response'**
  String get actionConfirm;

  /// No description provided for @actionEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get actionEdit;

  /// No description provided for @actionAppointment.
  ///
  /// In en, this message translates to:
  /// **'Request appointment'**
  String get actionAppointment;

  /// No description provided for @confirmExplain.
  ///
  /// In en, this message translates to:
  /// **'The patient receives this text exactly as written.'**
  String get confirmExplain;

  /// No description provided for @originalNotSent.
  ///
  /// In en, this message translates to:
  /// **'Original AI response (reference only, not sent)'**
  String get originalNotSent;

  /// No description provided for @yourResponse.
  ///
  /// In en, this message translates to:
  /// **'Your response to the patient'**
  String get yourResponse;

  /// No description provided for @patientNotified.
  ///
  /// In en, this message translates to:
  /// **'The patient will be notified:'**
  String get patientNotified;

  /// No description provided for @sendConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm and send'**
  String get sendConfirm;

  /// No description provided for @sendEdited.
  ///
  /// In en, this message translates to:
  /// **'Send edited response'**
  String get sendEdited;

  /// No description provided for @sendAppointment.
  ///
  /// In en, this message translates to:
  /// **'Send appointment request'**
  String get sendAppointment;

  /// No description provided for @noAiResponse.
  ///
  /// In en, this message translates to:
  /// **'There is no AI response to confirm. Write your own, or request an appointment.'**
  String get noAiResponse;

  /// No description provided for @decisionSent.
  ///
  /// In en, this message translates to:
  /// **'Your decision was sent to the patient.'**
  String get decisionSent;

  /// No description provided for @errorReviewStale.
  ///
  /// In en, this message translates to:
  /// **'This review has changed. It is now up to date: check it, then try again.'**
  String get errorReviewStale;

  /// No description provided for @errorReviewDecided.
  ///
  /// In en, this message translates to:
  /// **'This review already has a decision.'**
  String get errorReviewDecided;

  /// No description provided for @errorReviewAssigned.
  ///
  /// In en, this message translates to:
  /// **'This review is assigned to another doctor.'**
  String get errorReviewAssigned;

  /// No description provided for @reviewsWaiting.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nothing is waiting} =1{1 waiting} other{{count} waiting}}'**
  String reviewsWaiting(int count);

  /// No description provided for @appointmentsTitle.
  ///
  /// In en, this message translates to:
  /// **'My appointments'**
  String get appointmentsTitle;

  /// No description provided for @appointmentsCard.
  ///
  /// In en, this message translates to:
  /// **'Book a visit, pay, or change a time'**
  String get appointmentsCard;

  /// No description provided for @bookTitle.
  ///
  /// In en, this message translates to:
  /// **'Book an appointment'**
  String get bookTitle;

  /// No description provided for @bookLinked.
  ///
  /// In en, this message translates to:
  /// **'Your doctor asked to see you. This booking answers that request.'**
  String get bookLinked;

  /// No description provided for @specialty.
  ///
  /// In en, this message translates to:
  /// **'Specialty'**
  String get specialty;

  /// No description provided for @branch.
  ///
  /// In en, this message translates to:
  /// **'Branch'**
  String get branch;

  /// No description provided for @doctor.
  ///
  /// In en, this message translates to:
  /// **'Doctor'**
  String get doctor;

  /// No description provided for @day.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get day;

  /// No description provided for @time.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get time;

  /// No description provided for @noDoctors.
  ///
  /// In en, this message translates to:
  /// **'No doctor sees patients here now. Try another branch.'**
  String get noDoctors;

  /// No description provided for @noDays.
  ///
  /// In en, this message translates to:
  /// **'This doctor has no free times now.'**
  String get noDays;

  /// No description provided for @noTimes.
  ///
  /// In en, this message translates to:
  /// **'No times left on this day. Choose another day.'**
  String get noTimes;

  /// No description provided for @clinicTimes.
  ///
  /// In en, this message translates to:
  /// **'Times are on the clinic’s clock, which differs from your phone’s.'**
  String get clinicTimes;

  /// No description provided for @reserveTime.
  ///
  /// In en, this message translates to:
  /// **'Reserve this time'**
  String get reserveTime;

  /// No description provided for @total.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get total;

  /// No description provided for @free.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get free;

  /// No description provided for @payTitle.
  ///
  /// In en, this message translates to:
  /// **'Payment'**
  String get payTitle;

  /// No description provided for @payMethod.
  ///
  /// In en, this message translates to:
  /// **'Payment method'**
  String get payMethod;

  /// No description provided for @payCard.
  ///
  /// In en, this message translates to:
  /// **'Credit or debit card'**
  String get payCard;

  /// No description provided for @payWallet.
  ///
  /// In en, this message translates to:
  /// **'Mobile wallet'**
  String get payWallet;

  /// No description provided for @payNoMethods.
  ///
  /// In en, this message translates to:
  /// **'Online payment is not available now. Contact the clinic to book.'**
  String get payNoMethods;

  /// No description provided for @payRule.
  ///
  /// In en, this message translates to:
  /// **'The appointment is confirmed only after the clinic’s system receives the payment.'**
  String get payRule;

  /// No description provided for @confirmBooking.
  ///
  /// In en, this message translates to:
  /// **'Confirm booking'**
  String get confirmBooking;

  /// No description provided for @phone.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get phone;

  /// No description provided for @phoneNeeded.
  ///
  /// In en, this message translates to:
  /// **'The payment company needs your phone number. It is saved in your profile.'**
  String get phoneNeeded;

  /// No description provided for @phoneInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid phone number.'**
  String get phoneInvalid;

  /// No description provided for @saveAndPay.
  ///
  /// In en, this message translates to:
  /// **'Save and pay'**
  String get saveAndPay;

  /// No description provided for @otherTime.
  ///
  /// In en, this message translates to:
  /// **'Choose another time'**
  String get otherTime;

  /// No description provided for @holdOver.
  ///
  /// In en, this message translates to:
  /// **'This time is no longer reserved.'**
  String get holdOver;

  /// No description provided for @securePayment.
  ///
  /// In en, this message translates to:
  /// **'Secure payment'**
  String get securePayment;

  /// No description provided for @paymentWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the payment result…'**
  String get paymentWaiting;

  /// No description provided for @paymentWaitingBody.
  ///
  /// In en, this message translates to:
  /// **'This page updates by itself. You can also leave, and find the result in your appointments.'**
  String get paymentWaitingBody;

  /// No description provided for @openPayment.
  ///
  /// In en, this message translates to:
  /// **'Open the payment page'**
  String get openPayment;

  /// No description provided for @notPaidOther.
  ///
  /// In en, this message translates to:
  /// **'I have not paid. Choose another way'**
  String get notPaidOther;

  /// No description provided for @bookingConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Booking confirmed'**
  String get bookingConfirmed;

  /// No description provided for @paymentFailed.
  ///
  /// In en, this message translates to:
  /// **'Payment did not go through'**
  String get paymentFailed;

  /// No description provided for @paymentFailedBody.
  ///
  /// In en, this message translates to:
  /// **'Your appointment is not confirmed. You can try again.'**
  String get paymentFailedBody;

  /// No description provided for @paidTooLate.
  ///
  /// In en, this message translates to:
  /// **'Your payment arrived, but the time could not be booked'**
  String get paidTooLate;

  /// No description provided for @paidTooLateBody.
  ///
  /// In en, this message translates to:
  /// **'The clinic will review the refund.'**
  String get paidTooLateBody;

  /// No description provided for @paymentRefunded.
  ///
  /// In en, this message translates to:
  /// **'Your payment was refunded'**
  String get paymentRefunded;

  /// No description provided for @upcoming.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get upcoming;

  /// No description provided for @past.
  ///
  /// In en, this message translates to:
  /// **'Past'**
  String get past;

  /// No description provided for @waitingPayment.
  ///
  /// In en, this message translates to:
  /// **'Waiting for payment'**
  String get waitingPayment;

  /// No description provided for @noAppointments.
  ///
  /// In en, this message translates to:
  /// **'No appointments yet'**
  String get noAppointments;

  /// No description provided for @completePayment.
  ///
  /// In en, this message translates to:
  /// **'Complete payment'**
  String get completePayment;

  /// No description provided for @reschedule.
  ///
  /// In en, this message translates to:
  /// **'Change time'**
  String get reschedule;

  /// No description provided for @moveHere.
  ///
  /// In en, this message translates to:
  /// **'Move to this time'**
  String get moveHere;

  /// No description provided for @moved.
  ///
  /// In en, this message translates to:
  /// **'Your appointment was moved.'**
  String get moved;

  /// No description provided for @cancelAppointment.
  ///
  /// In en, this message translates to:
  /// **'Cancel appointment'**
  String get cancelAppointment;

  /// No description provided for @cancelQuestion.
  ///
  /// In en, this message translates to:
  /// **'Cancel this appointment?'**
  String get cancelQuestion;

  /// No description provided for @cancelBody.
  ///
  /// In en, this message translates to:
  /// **'Someone else can take the time. If you paid, the clinic reviews the refund.'**
  String get cancelBody;

  /// No description provided for @keepIt.
  ///
  /// In en, this message translates to:
  /// **'Keep it'**
  String get keepIt;

  /// No description provided for @visitCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get visitCompleted;

  /// No description provided for @visitNoShow.
  ///
  /// In en, this message translates to:
  /// **'Missed'**
  String get visitNoShow;

  /// No description provided for @visitCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get visitCancelled;

  /// No description provided for @visitExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get visitExpired;

  /// No description provided for @demoPayment.
  ///
  /// In en, this message translates to:
  /// **'Demo payment page'**
  String get demoPayment;

  /// No description provided for @demoPaymentBody.
  ///
  /// In en, this message translates to:
  /// **'Paymob’s secure page opens here in the real system. No money is charged.'**
  String get demoPaymentBody;

  /// No description provided for @demoPay.
  ///
  /// In en, this message translates to:
  /// **'Simulate successful payment'**
  String get demoPay;

  /// No description provided for @demoFail.
  ///
  /// In en, this message translates to:
  /// **'Simulate failed payment'**
  String get demoFail;

  /// No description provided for @errorSlotTaken.
  ///
  /// In en, this message translates to:
  /// **'This time was just taken. Choose another one.'**
  String get errorSlotTaken;

  /// No description provided for @errorPatientBusy.
  ///
  /// In en, this message translates to:
  /// **'You already have an appointment at this time.'**
  String get errorPatientBusy;

  /// No description provided for @errorInQueue.
  ///
  /// In en, this message translates to:
  /// **'You are already in the queue for this visit.'**
  String get errorInQueue;

  /// No description provided for @errorClosed.
  ///
  /// In en, this message translates to:
  /// **'This appointment can no longer be changed.'**
  String get errorClosed;

  /// No description provided for @errorHoldExpired.
  ///
  /// In en, this message translates to:
  /// **'Your reservation has expired. Choose a time again.'**
  String get errorHoldExpired;

  /// No description provided for @errorNotBookable.
  ///
  /// In en, this message translates to:
  /// **'This specialty does not take bookings now.'**
  String get errorNotBookable;

  /// No description provided for @errorPayment.
  ///
  /// In en, this message translates to:
  /// **'The payment service is not available now. Try again.'**
  String get errorPayment;

  /// No description provided for @errorNoRequest.
  ///
  /// In en, this message translates to:
  /// **'Your doctor’s request already has a booking.'**
  String get errorNoRequest;

  /// No description provided for @heldUntil.
  ///
  /// In en, this message translates to:
  /// **'Reserved for you until {time}'**
  String heldUntil(String time);

  /// No description provided for @pay.
  ///
  /// In en, this message translates to:
  /// **'Pay {amount}'**
  String pay(String amount);

  /// No description provided for @messagesTitle.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get messagesTitle;

  /// No description provided for @messagesCardPatient.
  ///
  /// In en, this message translates to:
  /// **'Write to a doctor you have a visit with'**
  String get messagesCardPatient;

  /// No description provided for @messagesCardDoctor.
  ///
  /// In en, this message translates to:
  /// **'Answer your patients'**
  String get messagesCardDoctor;

  /// No description provided for @noThreadsPatient.
  ///
  /// In en, this message translates to:
  /// **'Book an appointment to message a doctor.'**
  String get noThreadsPatient;

  /// No description provided for @noThreadsDoctor.
  ///
  /// In en, this message translates to:
  /// **'No messages yet. Patients with a visit appear here.'**
  String get noThreadsDoctor;

  /// No description provided for @searchName.
  ///
  /// In en, this message translates to:
  /// **'Search by name'**
  String get searchName;

  /// No description provided for @noMatches.
  ///
  /// In en, this message translates to:
  /// **'No matching conversations'**
  String get noMatches;

  /// No description provided for @noMessages.
  ///
  /// In en, this message translates to:
  /// **'No messages yet.'**
  String get noMessages;

  /// No description provided for @firstMessage.
  ///
  /// In en, this message translates to:
  /// **'No messages yet. Write the first one.'**
  String get firstMessage;

  /// No description provided for @writeMessage.
  ///
  /// In en, this message translates to:
  /// **'Write a message…'**
  String get writeMessage;

  /// No description provided for @you.
  ///
  /// In en, this message translates to:
  /// **'You:'**
  String get you;

  /// No description provided for @photo.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get photo;

  /// No description provided for @voiceNote.
  ///
  /// In en, this message translates to:
  /// **'Voice note'**
  String get voiceNote;

  /// No description provided for @video.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get video;

  /// No description provided for @yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get yesterday;

  /// No description provided for @receiptSent.
  ///
  /// In en, this message translates to:
  /// **'Sent'**
  String get receiptSent;

  /// No description provided for @receiptDelivered.
  ///
  /// In en, this message translates to:
  /// **'Delivered'**
  String get receiptDelivered;

  /// No description provided for @receiptRead.
  ///
  /// In en, this message translates to:
  /// **'Read'**
  String get receiptRead;

  /// No description provided for @sending.
  ///
  /// In en, this message translates to:
  /// **'Sending…'**
  String get sending;

  /// No description provided for @doctorEmergencyTitle.
  ///
  /// In en, this message translates to:
  /// **'Emergency in your specialty'**
  String get doctorEmergencyTitle;

  /// No description provided for @doctorEmergencyBody.
  ///
  /// In en, this message translates to:
  /// **'The AI chat found a danger sign and told the patient to call 123. Please review it now.'**
  String get doctorEmergencyBody;

  /// No description provided for @openReview.
  ///
  /// In en, this message translates to:
  /// **'Open the review'**
  String get openReview;

  /// No description provided for @later.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get later;

  /// No description provided for @errorThread.
  ///
  /// In en, this message translates to:
  /// **'You cannot message this person.'**
  String get errorThread;

  /// No description provided for @errorNoApp.
  ///
  /// In en, this message translates to:
  /// **'No app on this phone can open this file.'**
  String get errorNoApp;

  /// No description provided for @messagesUnread.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No unread messages} one{{count} unread message} other{{count} unread messages}}'**
  String messagesUnread(int count);

  /// No description provided for @physioTitle.
  ///
  /// In en, this message translates to:
  /// **'Smart Physical Therapy'**
  String get physioTitle;

  /// No description provided for @physioEntry.
  ///
  /// In en, this message translates to:
  /// **'Do your prescribed exercises with the camera guide'**
  String get physioEntry;

  /// No description provided for @physioExercises.
  ///
  /// In en, this message translates to:
  /// **'Prescribed exercises'**
  String get physioExercises;

  /// No description provided for @physioNoExercises.
  ///
  /// In en, this message translates to:
  /// **'Your therapist has not added exercises yet.'**
  String get physioNoExercises;

  /// No description provided for @physioHistory.
  ///
  /// In en, this message translates to:
  /// **'My sessions'**
  String get physioHistory;

  /// No description provided for @physioNoSessions.
  ///
  /// In en, this message translates to:
  /// **'No sessions yet.'**
  String get physioNoSessions;

  /// No description provided for @physioAwaiting.
  ///
  /// In en, this message translates to:
  /// **'Awaiting review'**
  String get physioAwaiting;

  /// No description provided for @physioReviewed.
  ///
  /// In en, this message translates to:
  /// **'Reviewed by your therapist'**
  String get physioReviewed;

  /// No description provided for @physioReviewedShort.
  ///
  /// In en, this message translates to:
  /// **'Reviewed'**
  String get physioReviewedShort;

  /// No description provided for @physioStart.
  ///
  /// In en, this message translates to:
  /// **'Start with the camera'**
  String get physioStart;

  /// No description provided for @physioNoCamera.
  ///
  /// In en, this message translates to:
  /// **'The camera guide is not available for this exercise. Log it by hand below.'**
  String get physioNoCamera;

  /// No description provided for @physioPrivacy.
  ///
  /// In en, this message translates to:
  /// **'The video stays on this phone. Only the measured angles are sent to your therapist.'**
  String get physioPrivacy;

  /// No description provided for @physioSafety.
  ///
  /// In en, this message translates to:
  /// **'A guide, not a medical assessment. Stop if you feel pain or dizziness.'**
  String get physioSafety;

  /// No description provided for @physioFacing.
  ///
  /// In en, this message translates to:
  /// **'Lean the phone upright and step back until your body is in the picture. Face the camera.'**
  String get physioFacing;

  /// No description provided for @physioSideOn.
  ///
  /// In en, this message translates to:
  /// **'Lean the phone upright and step back until your body is in the picture. Stand or sit side-on to the camera.'**
  String get physioSideOn;

  /// No description provided for @physioLog.
  ///
  /// In en, this message translates to:
  /// **'Log this session'**
  String get physioLog;

  /// No description provided for @setsDone.
  ///
  /// In en, this message translates to:
  /// **'Sets done'**
  String get setsDone;

  /// No description provided for @repsDone.
  ///
  /// In en, this message translates to:
  /// **'Reps done, in total'**
  String get repsDone;

  /// No description provided for @sets.
  ///
  /// In en, this message translates to:
  /// **'Sets'**
  String get sets;

  /// No description provided for @reps.
  ///
  /// In en, this message translates to:
  /// **'Reps in each set'**
  String get reps;

  /// No description provided for @painQuestion.
  ///
  /// In en, this message translates to:
  /// **'Pain during the exercise, from 0 (none) to 10 (worst)'**
  String get painQuestion;

  /// No description provided for @painStrong.
  ///
  /// In en, this message translates to:
  /// **'That is strong pain. Stop this exercise and contact your therapist.'**
  String get painStrong;

  /// No description provided for @physioSave.
  ///
  /// In en, this message translates to:
  /// **'Save session'**
  String get physioSave;

  /// No description provided for @physioSaved.
  ///
  /// In en, this message translates to:
  /// **'Session saved for your therapist'**
  String get physioSaved;

  /// No description provided for @removeCameraResult.
  ///
  /// In en, this message translates to:
  /// **'Remove the camera result'**
  String get removeCameraResult;

  /// No description provided for @finish.
  ///
  /// In en, this message translates to:
  /// **'Finish'**
  String get finish;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @resume.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get resume;

  /// No description provided for @switchCamera.
  ///
  /// In en, this message translates to:
  /// **'Switch camera'**
  String get switchCamera;

  /// No description provided for @sampleMotion.
  ///
  /// In en, this message translates to:
  /// **'Sample motion, not your camera'**
  String get sampleMotion;

  /// No description provided for @cueInView.
  ///
  /// In en, this message translates to:
  /// **'Step back until your whole body is in the picture'**
  String get cueInView;

  /// No description provided for @cueStart.
  ///
  /// In en, this message translates to:
  /// **'Get into the starting position'**
  String get cueStart;

  /// No description provided for @cueReady.
  ///
  /// In en, this message translates to:
  /// **'Ready. Start slowly'**
  String get cueReady;

  /// No description provided for @cueFurther.
  ///
  /// In en, this message translates to:
  /// **'A little further'**
  String get cueFurther;

  /// No description provided for @cueReturn.
  ///
  /// In en, this message translates to:
  /// **'Good. Now go back slowly'**
  String get cueReturn;

  /// No description provided for @cueTooFar.
  ///
  /// In en, this message translates to:
  /// **'That is too far. Go back slowly'**
  String get cueTooFar;

  /// No description provided for @cueGood.
  ///
  /// In en, this message translates to:
  /// **'Good rep'**
  String get cueGood;

  /// No description provided for @cueShort.
  ///
  /// In en, this message translates to:
  /// **'Go further next time'**
  String get cueShort;

  /// No description provided for @cueOver.
  ///
  /// In en, this message translates to:
  /// **'Do not go so far next time'**
  String get cueOver;

  /// No description provided for @cueSlower.
  ///
  /// In en, this message translates to:
  /// **'Move more slowly'**
  String get cueSlower;

  /// No description provided for @cueSetDone.
  ///
  /// In en, this message translates to:
  /// **'Set done. Take a short rest'**
  String get cueSetDone;

  /// No description provided for @cueAllDone.
  ///
  /// In en, this message translates to:
  /// **'All sets done. Well done!'**
  String get cueAllDone;

  /// No description provided for @cuePaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get cuePaused;

  /// No description provided for @tabSessions.
  ///
  /// In en, this message translates to:
  /// **'Sessions'**
  String get tabSessions;

  /// No description provided for @tabExercises.
  ///
  /// In en, this message translates to:
  /// **'Exercises'**
  String get tabExercises;

  /// No description provided for @commentOptional.
  ///
  /// In en, this message translates to:
  /// **'Comment (optional)'**
  String get commentOptional;

  /// No description provided for @confirmReviewed.
  ///
  /// In en, this message translates to:
  /// **'Confirm reviewed'**
  String get confirmReviewed;

  /// No description provided for @prescribe.
  ///
  /// In en, this message translates to:
  /// **'Prescribe an exercise'**
  String get prescribe;

  /// No description provided for @prescribeAction.
  ///
  /// In en, this message translates to:
  /// **'Prescribe'**
  String get prescribeAction;

  /// No description provided for @prescribed.
  ///
  /// In en, this message translates to:
  /// **'Exercise prescribed'**
  String get prescribed;

  /// No description provided for @prescribeRule.
  ///
  /// In en, this message translates to:
  /// **'Prescribing the same exercise again replaces it.'**
  String get prescribeRule;

  /// No description provided for @patientLabel.
  ///
  /// In en, this message translates to:
  /// **'Patient'**
  String get patientLabel;

  /// No description provided for @exerciseLabel.
  ///
  /// In en, this message translates to:
  /// **'Exercise'**
  String get exerciseLabel;

  /// No description provided for @noPatients.
  ///
  /// In en, this message translates to:
  /// **'No patients yet.'**
  String get noPatients;

  /// No description provided for @noPrescriptions.
  ///
  /// In en, this message translates to:
  /// **'No exercises prescribed yet.'**
  String get noPrescriptions;

  /// No description provided for @byHand.
  ///
  /// In en, this message translates to:
  /// **'Logged by hand'**
  String get byHand;

  /// No description provided for @errorPhysioBooking.
  ///
  /// In en, this message translates to:
  /// **'Book a physical therapy appointment first.'**
  String get errorPhysioBooking;

  /// No description provided for @errorPhysioTherapist.
  ///
  /// In en, this message translates to:
  /// **'Only physical therapy doctors can do this.'**
  String get errorPhysioTherapist;

  /// No description provided for @errorPhysioPatient.
  ///
  /// In en, this message translates to:
  /// **'This patient has no physical therapy visit yet.'**
  String get errorPhysioPatient;

  /// No description provided for @errorPhysioInactive.
  ///
  /// In en, this message translates to:
  /// **'This exercise is no longer prescribed to you.'**
  String get errorPhysioInactive;

  /// No description provided for @errorPhysioConfirmed.
  ///
  /// In en, this message translates to:
  /// **'This session was already reviewed.'**
  String get errorPhysioConfirmed;

  /// No description provided for @errorCameraDenied.
  ///
  /// In en, this message translates to:
  /// **'The camera is not allowed. Allow it in the phone’s settings, or log the session by hand.'**
  String get errorCameraDenied;

  /// No description provided for @errorCamera.
  ///
  /// In en, this message translates to:
  /// **'The camera cannot be used now. You can log the session by hand.'**
  String get errorCamera;

  /// No description provided for @physioPlan.
  ///
  /// In en, this message translates to:
  /// **'{sets} sets × {reps} reps'**
  String physioPlan(int sets, int reps);

  /// No description provided for @physioDone.
  ///
  /// In en, this message translates to:
  /// **'{sets} sets, {reps} reps, pain {pain}/10'**
  String physioDone(int sets, int reps, int pain);

  /// No description provided for @physioForm.
  ///
  /// In en, this message translates to:
  /// **'Good form in {percent}% of reps'**
  String physioForm(int percent);

  /// No description provided for @cameraResult.
  ///
  /// In en, this message translates to:
  /// **'The camera counted {reps} reps, {good} with good form.'**
  String cameraResult(int reps, int good);

  /// No description provided for @setOf.
  ///
  /// In en, this message translates to:
  /// **'Set {set} of {sets}'**
  String setOf(int set, int sets);

  /// No description provided for @numberRange.
  ///
  /// In en, this message translates to:
  /// **'Enter a number from {min} to {max}.'**
  String numberRange(int min, int max);

  /// No description provided for @physioWaiting.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No sessions to review} =1{1 session to review} other{{count} sessions to review}}'**
  String physioWaiting(int count);

  /// No description provided for @myFigures.
  ///
  /// In en, this message translates to:
  /// **'My figures'**
  String get myFigures;

  /// No description provided for @myFiguresCard.
  ///
  /// In en, this message translates to:
  /// **'Your visits and AI reviews'**
  String get myFiguresCard;

  /// No description provided for @clinicFigures.
  ///
  /// In en, this message translates to:
  /// **'Clinic figures'**
  String get clinicFigures;

  /// No description provided for @clinicFiguresCard.
  ///
  /// In en, this message translates to:
  /// **'Visits, revenue and the Power BI report'**
  String get clinicFiguresCard;

  /// No description provided for @visitsToday.
  ///
  /// In en, this message translates to:
  /// **'Visits today'**
  String get visitsToday;

  /// No description provided for @visits.
  ///
  /// In en, this message translates to:
  /// **'Visits'**
  String get visits;

  /// No description provided for @attended.
  ///
  /// In en, this message translates to:
  /// **'Attended'**
  String get attended;

  /// No description provided for @noShows.
  ///
  /// In en, this message translates to:
  /// **'No-shows'**
  String get noShows;

  /// No description provided for @cancelledVisits.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get cancelledVisits;

  /// No description provided for @revenue.
  ///
  /// In en, this message translates to:
  /// **'Revenue'**
  String get revenue;

  /// No description provided for @reviewedByMe.
  ///
  /// In en, this message translates to:
  /// **'Reviewed by you'**
  String get reviewedByMe;

  /// No description provided for @waitingForReview.
  ///
  /// In en, this message translates to:
  /// **'Waiting for review'**
  String get waitingForReview;

  /// No description provided for @now.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get now;

  /// No description provided for @visitsPerDay.
  ///
  /// In en, this message translates to:
  /// **'Visits per day'**
  String get visitsPerDay;

  /// No description provided for @visitsPerWeek.
  ///
  /// In en, this message translates to:
  /// **'Visits per week'**
  String get visitsPerWeek;

  /// No description provided for @noVisitsInPeriod.
  ///
  /// In en, this message translates to:
  /// **'No visits in this period.'**
  String get noVisitsInPeriod;

  /// No description provided for @showNumbers.
  ///
  /// In en, this message translates to:
  /// **'Show the numbers'**
  String get showNumbers;

  /// No description provided for @figuresNote.
  ///
  /// In en, this message translates to:
  /// **'Days follow the clinic’s calendar. Visits include cancelled ones and those not closed yet.'**
  String get figuresNote;

  /// No description provided for @reportTitle.
  ///
  /// In en, this message translates to:
  /// **'Power BI report'**
  String get reportTitle;

  /// No description provided for @reportBody.
  ///
  /// In en, this message translates to:
  /// **'Open the full report'**
  String get reportBody;

  /// No description provided for @reportMissing.
  ///
  /// In en, this message translates to:
  /// **'Not set up yet. Add its link on the NABD website.'**
  String get reportMissing;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @waitingToSend.
  ///
  /// In en, this message translates to:
  /// **'Not sent yet. It will be sent when you are back online.'**
  String get waitingToSend;

  /// No description provided for @waitingEmergency.
  ///
  /// In en, this message translates to:
  /// **'If this is an emergency, do not wait. Call 123 now.'**
  String get waitingEmergency;

  /// No description provided for @sendNow.
  ///
  /// In en, this message translates to:
  /// **'Send now'**
  String get sendNow;

  /// No description provided for @signOutUnsentTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign out with unsent messages?'**
  String get signOutUnsentTitle;

  /// No description provided for @signOutUnsent.
  ///
  /// In en, this message translates to:
  /// **'Your waiting messages will be deleted from this phone.'**
  String get signOutUnsent;

  /// No description provided for @lastDays.
  ///
  /// In en, this message translates to:
  /// **'{count} days'**
  String lastDays(int count);

  /// No description provided for @ofExpected.
  ///
  /// In en, this message translates to:
  /// **'{percent}% of expected'**
  String ofExpected(int percent);

  /// No description provided for @weekFrom.
  ///
  /// In en, this message translates to:
  /// **'Week from {day}'**
  String weekFrom(String day);

  /// No description provided for @visitCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No visits} =1{1 visit} other{{count} visits}}'**
  String visitCount(int count);

  /// No description provided for @messagesWaiting.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 message is waiting to be sent.} other{{count} messages are waiting to be sent.}}'**
  String messagesWaiting(int count);

  /// No description provided for @skip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skip;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @getStarted.
  ///
  /// In en, this message translates to:
  /// **'Get started'**
  String get getStarted;

  /// No description provided for @welcomeDoctorTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose your perfect doctor'**
  String get welcomeDoctorTitle;

  /// No description provided for @welcomeDoctorBody.
  ///
  /// In en, this message translates to:
  /// **'Find the right specialist for your needs.'**
  String get welcomeDoctorBody;

  /// No description provided for @welcomeBookTitle.
  ///
  /// In en, this message translates to:
  /// **'Schedule your appointments'**
  String get welcomeBookTitle;

  /// No description provided for @welcomeBookBody.
  ///
  /// In en, this message translates to:
  /// **'With NABD, booking is simple. Your wellness starts here.'**
  String get welcomeBookBody;

  /// No description provided for @welcomeCareTitle.
  ///
  /// In en, this message translates to:
  /// **'Get answers a doctor has checked'**
  String get welcomeCareTitle;

  /// No description provided for @welcomeCareBody.
  ///
  /// In en, this message translates to:
  /// **'Describe your symptoms to NABD AI. A doctor reviews every conversation.'**
  String get welcomeCareBody;

  /// No description provided for @patientLoginLead.
  ///
  /// In en, this message translates to:
  /// **'Sign in to book doctors and care for your health.'**
  String get patientLoginLead;

  /// No description provided for @doctorWelcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome, Doctor'**
  String get doctorWelcome;

  /// No description provided for @doctorLoginLead.
  ///
  /// In en, this message translates to:
  /// **'Sign in to review cases and follow your patients.'**
  String get doctorLoginLead;

  /// No description provided for @doctorAccounts.
  ///
  /// In en, this message translates to:
  /// **'Doctor accounts are created by the clinic.'**
  String get doctorAccounts;

  /// No description provided for @setFirstPassword.
  ///
  /// In en, this message translates to:
  /// **'First time? Set your password'**
  String get setFirstPassword;

  /// No description provided for @fillDemo.
  ///
  /// In en, this message translates to:
  /// **'Fill in the demo account'**
  String get fillDemo;

  /// No description provided for @patientHomeLead.
  ///
  /// In en, this message translates to:
  /// **'How are you feeling today?'**
  String get patientHomeLead;

  /// No description provided for @doctorHomeLead.
  ///
  /// In en, this message translates to:
  /// **'Here is what needs you today.'**
  String get doctorHomeLead;

  /// No description provided for @searchDoctors.
  ///
  /// In en, this message translates to:
  /// **'Search for a doctor or specialty'**
  String get searchDoctors;

  /// No description provided for @yourSchedule.
  ///
  /// In en, this message translates to:
  /// **'Your schedule'**
  String get yourSchedule;

  /// No description provided for @seeMore.
  ///
  /// In en, this message translates to:
  /// **'See more'**
  String get seeMore;

  /// No description provided for @noUpcoming.
  ///
  /// In en, this message translates to:
  /// **'No upcoming visits.'**
  String get noUpcoming;

  /// No description provided for @categories.
  ///
  /// In en, this message translates to:
  /// **'Specialties'**
  String get categories;

  /// No description provided for @ourDoctors.
  ///
  /// In en, this message translates to:
  /// **'Our doctors'**
  String get ourDoctors;

  /// No description provided for @book.
  ///
  /// In en, this message translates to:
  /// **'Book'**
  String get book;

  /// No description provided for @noDoctorsFound.
  ///
  /// In en, this message translates to:
  /// **'No doctors match your search.'**
  String get noDoctorsFound;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navVisits.
  ///
  /// In en, this message translates to:
  /// **'Visits'**
  String get navVisits;

  /// No description provided for @navChats.
  ///
  /// In en, this message translates to:
  /// **'Chats'**
  String get navChats;

  /// No description provided for @navReviews.
  ///
  /// In en, this message translates to:
  /// **'Reviews'**
  String get navReviews;

  /// No description provided for @navAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get navAccount;

  /// No description provided for @darkMode.
  ///
  /// In en, this message translates to:
  /// **'Dark mode'**
  String get darkMode;

  /// No description provided for @myClinic.
  ///
  /// In en, this message translates to:
  /// **'Clinic'**
  String get myClinic;

  /// No description provided for @yearsOfExperience.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 year of experience} other{{count} years of experience}}'**
  String yearsOfExperience(int count);

  /// No description provided for @notificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notificationsTitle;

  /// No description provided for @noNotifications.
  ///
  /// In en, this message translates to:
  /// **'No notifications yet.'**
  String get noNotifications;

  /// No description provided for @unread.
  ///
  /// In en, this message translates to:
  /// **'Unread'**
  String get unread;

  /// No description provided for @queueTitle.
  ///
  /// In en, this message translates to:
  /// **'Live queue'**
  String get queueTitle;

  /// No description provided for @navQueue.
  ///
  /// In en, this message translates to:
  /// **'Queue'**
  String get navQueue;

  /// No description provided for @queueNone.
  ///
  /// In en, this message translates to:
  /// **'You are not in a queue today.'**
  String get queueNone;

  /// No description provided for @queueHow.
  ///
  /// In en, this message translates to:
  /// **'Check in from My appointments when you arrive, from one hour before your visit.'**
  String get queueHow;

  /// No description provided for @queueLive.
  ///
  /// In en, this message translates to:
  /// **'This page updates by itself.'**
  String get queueLive;

  /// No description provided for @nowServing.
  ///
  /// In en, this message translates to:
  /// **'Now serving'**
  String get nowServing;

  /// No description provided for @yourTicket.
  ///
  /// In en, this message translates to:
  /// **'Your ticket'**
  String get yourTicket;

  /// No description provided for @queueYourTurn.
  ///
  /// In en, this message translates to:
  /// **'It is your turn. Please enter the clinic.'**
  String get queueYourTurn;

  /// No description provided for @queueSkipped.
  ///
  /// In en, this message translates to:
  /// **'You were not there when called. Please ask at the reception.'**
  String get queueSkipped;

  /// No description provided for @queueDone.
  ///
  /// In en, this message translates to:
  /// **'Your visit is complete.'**
  String get queueDone;

  /// No description provided for @checkIn.
  ///
  /// In en, this message translates to:
  /// **'Check in'**
  String get checkIn;

  /// No description provided for @callNext.
  ///
  /// In en, this message translates to:
  /// **'Call the next patient'**
  String get callNext;

  /// No description provided for @finishVisit.
  ///
  /// In en, this message translates to:
  /// **'Finish the visit'**
  String get finishVisit;

  /// No description provided for @notHere.
  ///
  /// In en, this message translates to:
  /// **'Patient is not here'**
  String get notHere;

  /// No description provided for @callAgain.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get callAgain;

  /// No description provided for @queueNobody.
  ///
  /// In en, this message translates to:
  /// **'Nobody is with you now'**
  String get queueNobody;

  /// No description provided for @queueEmpty.
  ///
  /// In en, this message translates to:
  /// **'No patients are waiting.'**
  String get queueEmpty;

  /// No description provided for @queueStatusWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get queueStatusWaiting;

  /// No description provided for @queueStatusNow.
  ///
  /// In en, this message translates to:
  /// **'With the doctor'**
  String get queueStatusNow;

  /// No description provided for @queueStatusDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get queueStatusDone;

  /// No description provided for @queueStatusSkipped.
  ///
  /// In en, this message translates to:
  /// **'Not there'**
  String get queueStatusSkipped;

  /// No description provided for @errorQueueEarly.
  ///
  /// In en, this message translates to:
  /// **'You can check in from one hour before your appointment.'**
  String get errorQueueEarly;

  /// No description provided for @errorQueueDay.
  ///
  /// In en, this message translates to:
  /// **'Only a confirmed visit today can join the queue.'**
  String get errorQueueDay;

  /// No description provided for @errorQueueBusy.
  ///
  /// In en, this message translates to:
  /// **'Finish the current visit first.'**
  String get errorQueueBusy;

  /// No description provided for @errorQueueMoved.
  ///
  /// In en, this message translates to:
  /// **'This place in the queue has already changed.'**
  String get errorQueueMoved;

  /// No description provided for @queueAhead.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{You are next} =1{1 patient ahead of you} other{{count} patients ahead of you}}'**
  String queueAhead(int count);

  /// No description provided for @queueWaiting.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nobody is waiting} =1{1 patient is waiting} other{{count} patients are waiting}}'**
  String queueWaiting(int count);

  /// No description provided for @notificationsUnread.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 unread notification} other{{count} unread notifications}}'**
  String notificationsUnread(int count);

  /// No description provided for @queueCardTitle.
  ///
  /// In en, this message translates to:
  /// **'You are in the queue: number {number}'**
  String queueCardTitle(int number);

  /// No description provided for @queueEntry.
  ///
  /// In en, this message translates to:
  /// **'{number}. {name}'**
  String queueEntry(int number, String name);

  /// No description provided for @queueToday.
  ///
  /// In en, this message translates to:
  /// **'Your patients at the clinic today'**
  String get queueToday;

  /// No description provided for @recordsTitle.
  ///
  /// In en, this message translates to:
  /// **'Medical history'**
  String get recordsTitle;

  /// No description provided for @recordsCard.
  ///
  /// In en, this message translates to:
  /// **'Your prescriptions, test results and files'**
  String get recordsCard;

  /// No description provided for @prescriptionsTab.
  ///
  /// In en, this message translates to:
  /// **'Prescriptions'**
  String get prescriptionsTab;

  /// No description provided for @filesTab.
  ///
  /// In en, this message translates to:
  /// **'Labs and files'**
  String get filesTab;

  /// No description provided for @noFiles.
  ///
  /// In en, this message translates to:
  /// **'No files yet.'**
  String get noFiles;

  /// No description provided for @labTest.
  ///
  /// In en, this message translates to:
  /// **'Lab test'**
  String get labTest;

  /// No description provided for @radiology.
  ///
  /// In en, this message translates to:
  /// **'Radiology'**
  String get radiology;

  /// No description provided for @otherDocument.
  ///
  /// In en, this message translates to:
  /// **'Other document'**
  String get otherDocument;

  /// No description provided for @diagnosis.
  ///
  /// In en, this message translates to:
  /// **'Diagnosis'**
  String get diagnosis;

  /// No description provided for @dosage.
  ///
  /// In en, this message translates to:
  /// **'Dosage'**
  String get dosage;

  /// No description provided for @frequency.
  ///
  /// In en, this message translates to:
  /// **'Frequency'**
  String get frequency;

  /// No description provided for @duration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get duration;

  /// No description provided for @instructions.
  ///
  /// In en, this message translates to:
  /// **'Instructions'**
  String get instructions;

  /// No description provided for @requestedTests.
  ///
  /// In en, this message translates to:
  /// **'Requested tests'**
  String get requestedTests;

  /// No description provided for @doctorNotes.
  ///
  /// In en, this message translates to:
  /// **'Doctor’s notes'**
  String get doctorNotes;

  /// No description provided for @doctorComment.
  ///
  /// In en, this message translates to:
  /// **'Doctor’s comment'**
  String get doctorComment;

  /// No description provided for @fileIsPrivate.
  ///
  /// In en, this message translates to:
  /// **'Only you can see this file.'**
  String get fileIsPrivate;

  /// No description provided for @fileWaits.
  ///
  /// In en, this message translates to:
  /// **'Waiting for a doctor: {specialty}'**
  String fileWaits(String specialty);

  /// No description provided for @uploadTitle.
  ///
  /// In en, this message translates to:
  /// **'Upload a file'**
  String get uploadTitle;

  /// No description provided for @uploadChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose a photo or PDF'**
  String get uploadChoose;

  /// No description provided for @uploadLimits.
  ///
  /// In en, this message translates to:
  /// **'Lab results, X-rays, scans or reports, up to 10 MB'**
  String get uploadLimits;

  /// No description provided for @uploadSend.
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get uploadSend;

  /// No description provided for @uploadDone.
  ///
  /// In en, this message translates to:
  /// **'Your file was uploaded.'**
  String get uploadDone;

  /// No description provided for @fileKind.
  ///
  /// In en, this message translates to:
  /// **'Type of file'**
  String get fileKind;

  /// No description provided for @whoSees.
  ///
  /// In en, this message translates to:
  /// **'Who can see it'**
  String get whoSees;

  /// No description provided for @onlyMe.
  ///
  /// In en, this message translates to:
  /// **'Only me'**
  String get onlyMe;

  /// No description provided for @doctorsOf.
  ///
  /// In en, this message translates to:
  /// **'Doctors: {specialty}'**
  String doctorsOf(String specialty);

  /// No description provided for @onlyMeHint.
  ///
  /// In en, this message translates to:
  /// **'No doctor sees this file.'**
  String get onlyMeHint;

  /// No description provided for @sharedHint.
  ///
  /// In en, this message translates to:
  /// **'Every doctor of this specialty can open this file and your medical record, and one can write a comment.'**
  String get sharedHint;

  /// No description provided for @noteOptional.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get noteOptional;

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'My profile'**
  String get profileTitle;

  /// No description provided for @profileSaved.
  ///
  /// In en, this message translates to:
  /// **'Profile saved'**
  String get profileSaved;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @area.
  ///
  /// In en, this message translates to:
  /// **'Area'**
  String get area;

  /// No description provided for @bloodType.
  ///
  /// In en, this message translates to:
  /// **'Blood type'**
  String get bloodType;

  /// No description provided for @notSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get notSet;

  /// No description provided for @allergies.
  ///
  /// In en, this message translates to:
  /// **'Allergies'**
  String get allergies;

  /// No description provided for @chronicConditions.
  ///
  /// In en, this message translates to:
  /// **'Chronic conditions'**
  String get chronicConditions;

  /// No description provided for @separateWithCommas.
  ///
  /// In en, this message translates to:
  /// **'Separate with commas'**
  String get separateWithCommas;

  /// No description provided for @entriesTooLong.
  ///
  /// In en, this message translates to:
  /// **'Use at most 50 short entries.'**
  String get entriesTooLong;

  /// No description provided for @insuranceTitle.
  ///
  /// In en, this message translates to:
  /// **'Medical insurance'**
  String get insuranceTitle;

  /// No description provided for @insuranceNone.
  ///
  /// In en, this message translates to:
  /// **'No insurance on file. Contact the clinic to add it.'**
  String get insuranceNone;

  /// No description provided for @insuranceChange.
  ///
  /// In en, this message translates to:
  /// **'Only the clinic can change these details.'**
  String get insuranceChange;

  /// No description provided for @insuranceValid.
  ///
  /// In en, this message translates to:
  /// **'Valid'**
  String get insuranceValid;

  /// No description provided for @insuranceExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get insuranceExpired;

  /// No description provided for @policyNumber.
  ///
  /// In en, this message translates to:
  /// **'Policy number'**
  String get policyNumber;

  /// No description provided for @coverage.
  ///
  /// In en, this message translates to:
  /// **'Coverage'**
  String get coverage;

  /// No description provided for @validUntil.
  ///
  /// In en, this message translates to:
  /// **'Valid until'**
  String get validUntil;

  /// No description provided for @noPrescribed.
  ///
  /// In en, this message translates to:
  /// **'No prescriptions yet. They appear here once your doctor sends them.'**
  String get noPrescribed;

  /// No description provided for @articlesTitle.
  ///
  /// In en, this message translates to:
  /// **'Health articles'**
  String get articlesTitle;

  /// No description provided for @noArticles.
  ///
  /// In en, this message translates to:
  /// **'No articles yet.'**
  String get noArticles;

  /// No description provided for @preventiveCare.
  ///
  /// In en, this message translates to:
  /// **'Preventive care'**
  String get preventiveCare;

  /// No description provided for @articleNote.
  ///
  /// In en, this message translates to:
  /// **'For general information only. It does not replace a visit to your doctor.'**
  String get articleNote;

  /// No description provided for @branchesTitle.
  ///
  /// In en, this message translates to:
  /// **'Our branches'**
  String get branchesTitle;

  /// No description provided for @branchesCard.
  ///
  /// In en, this message translates to:
  /// **'Addresses, hours and phone numbers'**
  String get branchesCard;

  /// No description provided for @noBranches.
  ///
  /// In en, this message translates to:
  /// **'No branches yet.'**
  String get noBranches;

  /// No description provided for @branchUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Not available now'**
  String get branchUnavailable;

  /// No description provided for @doctorHours.
  ///
  /// In en, this message translates to:
  /// **'When doctors are here'**
  String get doctorHours;

  /// No description provided for @callBranch.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get callBranch;

  /// No description provided for @directions.
  ///
  /// In en, this message translates to:
  /// **'Directions'**
  String get directions;

  /// No description provided for @whatsAppHello.
  ///
  /// In en, this message translates to:
  /// **'Hello, I would like to ask about an appointment.'**
  String get whatsAppHello;

  /// No description provided for @linkFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the link.'**
  String get linkFailed;

  /// No description provided for @patientsTitle.
  ///
  /// In en, this message translates to:
  /// **'My patients'**
  String get patientsTitle;

  /// No description provided for @patientsCard.
  ///
  /// In en, this message translates to:
  /// **'Records, prescriptions and shared files'**
  String get patientsCard;

  /// No description provided for @noPatientFound.
  ///
  /// In en, this message translates to:
  /// **'No patient with this name.'**
  String get noPatientFound;

  /// No description provided for @patientRecord.
  ///
  /// In en, this message translates to:
  /// **'Patient record'**
  String get patientRecord;

  /// No description provided for @openRecord.
  ///
  /// In en, this message translates to:
  /// **'Open the record'**
  String get openRecord;

  /// No description provided for @writePrescription.
  ///
  /// In en, this message translates to:
  /// **'Write a prescription'**
  String get writePrescription;

  /// No description provided for @noConditions.
  ///
  /// In en, this message translates to:
  /// **'No recorded allergies or chronic conditions'**
  String get noConditions;

  /// No description provided for @noPatientPrescriptions.
  ///
  /// In en, this message translates to:
  /// **'No prescriptions in your specialty yet.'**
  String get noPatientPrescriptions;

  /// No description provided for @noPatientFiles.
  ///
  /// In en, this message translates to:
  /// **'No files shared with your specialty.'**
  String get noPatientFiles;

  /// No description provided for @commentForPatient.
  ///
  /// In en, this message translates to:
  /// **'Comment for the patient'**
  String get commentForPatient;

  /// No description provided for @sendComment.
  ///
  /// In en, this message translates to:
  /// **'Send comment'**
  String get sendComment;

  /// No description provided for @medicationName.
  ///
  /// In en, this message translates to:
  /// **'Medicine name'**
  String get medicationName;

  /// No description provided for @addMedication.
  ///
  /// In en, this message translates to:
  /// **'Add another medicine'**
  String get addMedication;

  /// No description provided for @removeMedication.
  ///
  /// In en, this message translates to:
  /// **'Remove this medicine'**
  String get removeMedication;

  /// No description provided for @durationOptional.
  ///
  /// In en, this message translates to:
  /// **'Duration (optional)'**
  String get durationOptional;

  /// No description provided for @instructionsOptional.
  ///
  /// In en, this message translates to:
  /// **'Instructions (optional)'**
  String get instructionsOptional;

  /// No description provided for @notesOptional.
  ///
  /// In en, this message translates to:
  /// **'Notes for the patient (optional)'**
  String get notesOptional;

  /// No description provided for @testName.
  ///
  /// In en, this message translates to:
  /// **'Test name'**
  String get testName;

  /// No description provided for @addTest.
  ///
  /// In en, this message translates to:
  /// **'Add test'**
  String get addTest;

  /// No description provided for @removeTest.
  ///
  /// In en, this message translates to:
  /// **'Remove test'**
  String get removeTest;

  /// No description provided for @fieldNeeded.
  ///
  /// In en, this message translates to:
  /// **'Fill in this field.'**
  String get fieldNeeded;

  /// No description provided for @prescriptionEmpty.
  ///
  /// In en, this message translates to:
  /// **'Add a medicine or a test.'**
  String get prescriptionEmpty;

  /// No description provided for @prescriptionFinal.
  ///
  /// In en, this message translates to:
  /// **'The patient sees it at once, and it cannot be changed in the app.'**
  String get prescriptionFinal;

  /// No description provided for @prescriptionUnsure.
  ///
  /// In en, this message translates to:
  /// **'It may have been sent. Check the patient’s record before you send it again.'**
  String get prescriptionUnsure;

  /// No description provided for @sendPrescription.
  ///
  /// In en, this message translates to:
  /// **'Send to the patient'**
  String get sendPrescription;

  /// No description provided for @discardQuestion.
  ///
  /// In en, this message translates to:
  /// **'Leave without saving what you wrote?'**
  String get discardQuestion;

  /// No description provided for @discard.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get discard;

  /// No description provided for @keepWriting.
  ///
  /// In en, this message translates to:
  /// **'Keep writing'**
  String get keepWriting;

  /// No description provided for @myArticles.
  ///
  /// In en, this message translates to:
  /// **'My articles'**
  String get myArticles;

  /// No description provided for @myArticlesCard.
  ///
  /// In en, this message translates to:
  /// **'Write health articles for patients'**
  String get myArticlesCard;

  /// No description provided for @noArticlesYours.
  ///
  /// In en, this message translates to:
  /// **'You have not published any articles yet.'**
  String get noArticlesYours;

  /// No description provided for @writeArticle.
  ///
  /// In en, this message translates to:
  /// **'Write an article'**
  String get writeArticle;

  /// No description provided for @editArticle.
  ///
  /// In en, this message translates to:
  /// **'Edit article'**
  String get editArticle;

  /// No description provided for @deleteArticle.
  ///
  /// In en, this message translates to:
  /// **'Delete article'**
  String get deleteArticle;

  /// No description provided for @deleteArticleQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete this article?'**
  String get deleteArticleQuestion;

  /// No description provided for @deleteArticleBody.
  ///
  /// In en, this message translates to:
  /// **'Patients will no longer see it. This cannot be undone.'**
  String get deleteArticleBody;

  /// No description provided for @articleLanguages.
  ///
  /// In en, this message translates to:
  /// **'Write in Arabic, English or both. Everyone who visits the clinic can read it.'**
  String get articleLanguages;

  /// No description provided for @articleTopic.
  ///
  /// In en, this message translates to:
  /// **'Topic'**
  String get articleTopic;

  /// No description provided for @titleArabic.
  ///
  /// In en, this message translates to:
  /// **'Title in Arabic'**
  String get titleArabic;

  /// No description provided for @bodyArabic.
  ///
  /// In en, this message translates to:
  /// **'Text in Arabic'**
  String get bodyArabic;

  /// No description provided for @titleEnglish.
  ///
  /// In en, this message translates to:
  /// **'Title in English'**
  String get titleEnglish;

  /// No description provided for @bodyEnglish.
  ///
  /// In en, this message translates to:
  /// **'Text in English'**
  String get bodyEnglish;

  /// No description provided for @chooseCover.
  ///
  /// In en, this message translates to:
  /// **'Choose a cover image'**
  String get chooseCover;

  /// No description provided for @publish.
  ///
  /// In en, this message translates to:
  /// **'Publish'**
  String get publish;

  /// No description provided for @articlePublished.
  ///
  /// In en, this message translates to:
  /// **'Your article is published.'**
  String get articlePublished;

  /// No description provided for @errorCoverSize.
  ///
  /// In en, this message translates to:
  /// **'The cover image must be at most 1 MB.'**
  String get errorCoverSize;

  /// No description provided for @patientNote.
  ///
  /// In en, this message translates to:
  /// **'Patient’s note: {note}'**
  String patientNote(String note);

  /// No description provided for @prescriptionSent.
  ///
  /// In en, this message translates to:
  /// **'Prescription sent to {name}.'**
  String prescriptionSent(String name);

  /// No description provided for @sendPrescriptionQuestion.
  ///
  /// In en, this message translates to:
  /// **'Send this prescription to {name}?'**
  String sendPrescriptionQuestion(String name);

  /// No description provided for @medicationNumber.
  ///
  /// In en, this message translates to:
  /// **'Medicine {number}'**
  String medicationNumber(int number);

  /// No description provided for @morePatients.
  ///
  /// In en, this message translates to:
  /// **'Showing {shown} of {total}. Search by name to find the others.'**
  String morePatients(int shown, int total);

  /// No description provided for @ageYears.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 year old} other{{count} years old}}'**
  String ageYears(int count);

  /// No description provided for @careDermatology.
  ///
  /// In en, this message translates to:
  /// **'Dermatology'**
  String get careDermatology;

  /// No description provided for @careOrthopedics.
  ///
  /// In en, this message translates to:
  /// **'Orthopedics'**
  String get careOrthopedics;

  /// No description provided for @carePhysio.
  ///
  /// In en, this message translates to:
  /// **'Physiotherapy'**
  String get carePhysio;

  /// No description provided for @careEnt.
  ///
  /// In en, this message translates to:
  /// **'ENT'**
  String get careEnt;

  /// No description provided for @careInternal.
  ///
  /// In en, this message translates to:
  /// **'Internal Medicine'**
  String get careInternal;

  /// No description provided for @careLabs.
  ///
  /// In en, this message translates to:
  /// **'Lab Tests & Radiology'**
  String get careLabs;

  /// No description provided for @askDermatology.
  ///
  /// In en, this message translates to:
  /// **'Skin and hair'**
  String get askDermatology;

  /// No description provided for @askOrthopedics.
  ///
  /// In en, this message translates to:
  /// **'Bones and joints'**
  String get askOrthopedics;

  /// No description provided for @askInternal.
  ///
  /// In en, this message translates to:
  /// **'General health'**
  String get askInternal;

  /// No description provided for @askEnt.
  ///
  /// In en, this message translates to:
  /// **'Sinuses and hearing'**
  String get askEnt;

  /// No description provided for @checkLabs.
  ///
  /// In en, this message translates to:
  /// **'Check Your Labs'**
  String get checkLabs;

  /// No description provided for @yourExercises.
  ///
  /// In en, this message translates to:
  /// **'Your Exercises'**
  String get yourExercises;

  /// No description provided for @askTitle.
  ///
  /// In en, this message translates to:
  /// **'Ask About Your Condition'**
  String get askTitle;

  /// No description provided for @askLead.
  ///
  /// In en, this message translates to:
  /// **'Choose a specialty. You can type or send a voice note.'**
  String get askLead;

  /// No description provided for @consentFirst.
  ///
  /// In en, this message translates to:
  /// **'Tick this box first, then choose your specialty.'**
  String get consentFirst;

  /// No description provided for @unavailableNow.
  ///
  /// In en, this message translates to:
  /// **'Unavailable now'**
  String get unavailableNow;

  /// No description provided for @workspaceLead.
  ///
  /// In en, this message translates to:
  /// **'A camera workspace, not a chat.'**
  String get workspaceLead;

  /// No description provided for @workspaceTile.
  ///
  /// In en, this message translates to:
  /// **'Live camera, timer and rep counter'**
  String get workspaceTile;

  /// No description provided for @scanLabTitle.
  ///
  /// In en, this message translates to:
  /// **'Scan & Lab Analysis'**
  String get scanLabTitle;

  /// No description provided for @scanLabLead.
  ///
  /// In en, this message translates to:
  /// **'Two separate tools: one for scans, one for lab results.'**
  String get scanLabLead;

  /// No description provided for @radiologyTitle.
  ///
  /// In en, this message translates to:
  /// **'Radiology & Imaging Scans'**
  String get radiologyTitle;

  /// No description provided for @radiologyTile.
  ///
  /// In en, this message translates to:
  /// **'X-ray, CT, MRI or ultrasound'**
  String get radiologyTile;

  /// No description provided for @labResultsTitle.
  ///
  /// In en, this message translates to:
  /// **'Lab Tests & Results'**
  String get labResultsTitle;

  /// No description provided for @labResultsTile.
  ///
  /// In en, this message translates to:
  /// **'Upload a report or type your values'**
  String get labResultsTile;

  /// No description provided for @voiceRecord.
  ///
  /// In en, this message translates to:
  /// **'Record a voice note'**
  String get voiceRecord;

  /// No description provided for @voiceRecording.
  ///
  /// In en, this message translates to:
  /// **'Recording a voice note'**
  String get voiceRecording;

  /// No description provided for @voiceDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard recording'**
  String get voiceDiscard;

  /// No description provided for @voiceSend.
  ///
  /// In en, this message translates to:
  /// **'Stop and send'**
  String get voiceSend;

  /// No description provided for @voiceReady.
  ///
  /// In en, this message translates to:
  /// **'Ready to send'**
  String get voiceReady;

  /// No description provided for @voicePlay.
  ///
  /// In en, this message translates to:
  /// **'Play voice note'**
  String get voicePlay;

  /// No description provided for @voicePause.
  ///
  /// In en, this message translates to:
  /// **'Pause voice note'**
  String get voicePause;

  /// No description provided for @voicePosition.
  ///
  /// In en, this message translates to:
  /// **'Position in the voice note'**
  String get voicePosition;

  /// No description provided for @errorMicDenied.
  ///
  /// In en, this message translates to:
  /// **'NABD cannot use the microphone. Allow it here, or in the phone’s settings if you blocked it.'**
  String get errorMicDenied;

  /// No description provided for @errorMic.
  ///
  /// In en, this message translates to:
  /// **'The microphone cannot be used now. Another app may be using it.'**
  String get errorMic;

  /// No description provided for @errorVoiceShort.
  ///
  /// In en, this message translates to:
  /// **'That recording was too short. Record for at least one second.'**
  String get errorVoiceShort;

  /// No description provided for @errorVoicePlay.
  ///
  /// In en, this message translates to:
  /// **'This voice note cannot be played on this phone.'**
  String get errorVoicePlay;

  /// No description provided for @openSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get openSettings;

  /// No description provided for @closeLabel.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get closeLabel;

  /// No description provided for @cameraLive.
  ///
  /// In en, this message translates to:
  /// **'Live camera'**
  String get cameraLive;

  /// No description provided for @cameraIntro.
  ///
  /// In en, this message translates to:
  /// **'Turn on the camera to see yourself while you exercise.'**
  String get cameraIntro;

  /// No description provided for @cameraStart.
  ///
  /// In en, this message translates to:
  /// **'Start camera'**
  String get cameraStart;

  /// No description provided for @cameraStop.
  ///
  /// In en, this message translates to:
  /// **'Stop camera'**
  String get cameraStop;

  /// No description provided for @cameraPrivate.
  ///
  /// In en, this message translates to:
  /// **'The picture stays on this phone. Nothing is recorded or sent.'**
  String get cameraPrivate;

  /// No description provided for @workspaceCameraDenied.
  ///
  /// In en, this message translates to:
  /// **'NABD cannot use the camera. Allow it here, or in the phone’s settings if you blocked it. You can still exercise with the timer and counter.'**
  String get workspaceCameraDenied;

  /// No description provided for @workspaceCameraError.
  ///
  /// In en, this message translates to:
  /// **'The camera cannot be used now. You can still exercise with the timer and counter.'**
  String get workspaceCameraError;

  /// No description provided for @countYourself.
  ///
  /// In en, this message translates to:
  /// **'Automatic counting is not connected here yet, so count your own reps.'**
  String get countYourself;

  /// No description provided for @chooseExercises.
  ///
  /// In en, this message translates to:
  /// **'Choose Your Exercises'**
  String get chooseExercises;

  /// No description provided for @chooseExerciseFirst.
  ///
  /// In en, this message translates to:
  /// **'Choose an exercise below to load it here.'**
  String get chooseExerciseFirst;

  /// No description provided for @exerciseSafety.
  ///
  /// In en, this message translates to:
  /// **'General exercises, not a treatment plan. Stop if you feel pain or dizziness, and ask your doctor first after an injury or surgery.'**
  String get exerciseSafety;

  /// No description provided for @areaKnee.
  ///
  /// In en, this message translates to:
  /// **'Knee'**
  String get areaKnee;

  /// No description provided for @areaShoulder.
  ///
  /// In en, this message translates to:
  /// **'Shoulder'**
  String get areaShoulder;

  /// No description provided for @areaLowerBack.
  ///
  /// In en, this message translates to:
  /// **'Lower back'**
  String get areaLowerBack;

  /// No description provided for @areaNeck.
  ///
  /// In en, this message translates to:
  /// **'Neck'**
  String get areaNeck;

  /// No description provided for @areaPosture.
  ///
  /// In en, this message translates to:
  /// **'Posture'**
  String get areaPosture;

  /// No description provided for @exerciseAmount.
  ///
  /// In en, this message translates to:
  /// **'{sets} sets × {reps} reps'**
  String exerciseAmount(int sets, int reps);

  /// No description provided for @exerciseHold.
  ///
  /// In en, this message translates to:
  /// **'Hold {seconds} s'**
  String exerciseHold(int seconds);

  /// No description provided for @exerciseMinutes.
  ///
  /// In en, this message translates to:
  /// **'About {minutes} min'**
  String exerciseMinutes(int minutes);

  /// No description provided for @countRep.
  ///
  /// In en, this message translates to:
  /// **'Count a rep'**
  String get countRep;

  /// No description provided for @startTimer.
  ///
  /// In en, this message translates to:
  /// **'Start timer'**
  String get startTimer;

  /// No description provided for @resetSession.
  ///
  /// In en, this message translates to:
  /// **'Start again'**
  String get resetSession;

  /// No description provided for @repsLabel.
  ///
  /// In en, this message translates to:
  /// **'Reps'**
  String get repsLabel;

  /// No description provided for @timeLabel.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get timeLabel;

  /// No description provided for @exerciseDone.
  ///
  /// In en, this message translates to:
  /// **'Well done. You finished this exercise.'**
  String get exerciseDone;

  /// No description provided for @selectedLabel.
  ///
  /// In en, this message translates to:
  /// **'Selected'**
  String get selectedLabel;

  /// No description provided for @scanType.
  ///
  /// In en, this message translates to:
  /// **'Type of scan'**
  String get scanType;

  /// No description provided for @scanXray.
  ///
  /// In en, this message translates to:
  /// **'X-ray'**
  String get scanXray;

  /// No description provided for @scanCt.
  ///
  /// In en, this message translates to:
  /// **'CT scan'**
  String get scanCt;

  /// No description provided for @scanMri.
  ///
  /// In en, this message translates to:
  /// **'MRI'**
  String get scanMri;

  /// No description provided for @scanUltrasound.
  ///
  /// In en, this message translates to:
  /// **'Ultrasound'**
  String get scanUltrasound;

  /// No description provided for @radiologyLead.
  ///
  /// In en, this message translates to:
  /// **'Choose the type of scan, add the picture, then send it to a doctor.'**
  String get radiologyLead;

  /// No description provided for @addScan.
  ///
  /// In en, this message translates to:
  /// **'Take a photo or choose a file'**
  String get addScan;

  /// No description provided for @changeFile.
  ///
  /// In en, this message translates to:
  /// **'Change file'**
  String get changeFile;

  /// No description provided for @analyzeAi.
  ///
  /// In en, this message translates to:
  /// **'Analyze with AI'**
  String get analyzeAi;

  /// No description provided for @aiFindings.
  ///
  /// In en, this message translates to:
  /// **'AI findings'**
  String get aiFindings;

  /// No description provided for @findingsLabel.
  ///
  /// In en, this message translates to:
  /// **'Findings'**
  String get findingsLabel;

  /// No description provided for @plainSummary.
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get plainSummary;

  /// No description provided for @nextStep.
  ///
  /// In en, this message translates to:
  /// **'Next step'**
  String get nextStep;

  /// No description provided for @flagNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get flagNormal;

  /// No description provided for @flagAttention.
  ///
  /// In en, this message translates to:
  /// **'Needs attention'**
  String get flagAttention;

  /// No description provided for @flagUnclear.
  ///
  /// In en, this message translates to:
  /// **'Unclear'**
  String get flagUnclear;

  /// No description provided for @flagLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get flagLow;

  /// No description provided for @flagHigh.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get flagHigh;

  /// No description provided for @flagNoRange.
  ///
  /// In en, this message translates to:
  /// **'No range'**
  String get flagNoRange;

  /// No description provided for @scanNotConnected.
  ///
  /// In en, this message translates to:
  /// **'AI reading is not connected yet, so nothing was analysed. Send the file to a doctor instead.'**
  String get scanNotConnected;

  /// No description provided for @showSample.
  ///
  /// In en, this message translates to:
  /// **'Show a sample report'**
  String get showSample;

  /// No description provided for @hideSample.
  ///
  /// In en, this message translates to:
  /// **'Hide the sample'**
  String get hideSample;

  /// No description provided for @sampleOnly.
  ///
  /// In en, this message translates to:
  /// **'SAMPLE ONLY. This is not your result, and it was not made from any scan.'**
  String get sampleOnly;

  /// No description provided for @reviewSpecialty.
  ///
  /// In en, this message translates to:
  /// **'Which specialty should review it?'**
  String get reviewSpecialty;

  /// No description provided for @sendToDoctor.
  ///
  /// In en, this message translates to:
  /// **'Send to doctor'**
  String get sendToDoctor;

  /// No description provided for @sentToDoctor.
  ///
  /// In en, this message translates to:
  /// **'Sent to the doctor for review. The doctor’s comment will appear in your medical history.'**
  String get sentToDoctor;

  /// No description provided for @labResultsLead.
  ///
  /// In en, this message translates to:
  /// **'Upload your report for a doctor, or type the values to compare them with their ranges.'**
  String get labResultsLead;

  /// No description provided for @uploadReport.
  ///
  /// In en, this message translates to:
  /// **'Upload a report'**
  String get uploadReport;

  /// No description provided for @typeValues.
  ///
  /// In en, this message translates to:
  /// **'Type the values'**
  String get typeValues;

  /// No description provided for @readReport.
  ///
  /// In en, this message translates to:
  /// **'Read the report'**
  String get readReport;

  /// No description provided for @labNotConnected.
  ///
  /// In en, this message translates to:
  /// **'Reading reports automatically is not connected yet. Type the values yourself, or send the file to a doctor.'**
  String get labNotConnected;

  /// No description provided for @testLabel.
  ///
  /// In en, this message translates to:
  /// **'Test'**
  String get testLabel;

  /// No description provided for @yourResult.
  ///
  /// In en, this message translates to:
  /// **'Your result'**
  String get yourResult;

  /// No description provided for @rangeFrom.
  ///
  /// In en, this message translates to:
  /// **'Range from'**
  String get rangeFrom;

  /// No description provided for @rangeTo.
  ///
  /// In en, this message translates to:
  /// **'Range to'**
  String get rangeTo;

  /// No description provided for @rangeLabel.
  ///
  /// In en, this message translates to:
  /// **'Range: {range}'**
  String rangeLabel(String range);

  /// No description provided for @rangesDiffer.
  ///
  /// In en, this message translates to:
  /// **'Ranges differ between labs. Change them to the ones printed on your report.'**
  String get rangesDiffer;

  /// No description provided for @addResult.
  ///
  /// In en, this message translates to:
  /// **'Add result'**
  String get addResult;

  /// No description provided for @enterNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter a number'**
  String get enterNumber;

  /// No description provided for @yourResults.
  ///
  /// In en, this message translates to:
  /// **'Your results'**
  String get yourResults;

  /// No description provided for @noResults.
  ///
  /// In en, this message translates to:
  /// **'No results yet. Add one to see it compared with its range.'**
  String get noResults;

  /// No description provided for @removeResult.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}'**
  String removeResult(String name);

  /// No description provided for @plainWords.
  ///
  /// In en, this message translates to:
  /// **'In plain words'**
  String get plainWords;

  /// No description provided for @outsideRange.
  ///
  /// In en, this message translates to:
  /// **'Outside the range: {count} of {total} results.'**
  String outsideRange(int count, int total);

  /// No description provided for @allInRange.
  ///
  /// In en, this message translates to:
  /// **'None of these results is above or below its range.'**
  String get allInRange;

  /// No description provided for @aboveRange.
  ///
  /// In en, this message translates to:
  /// **'above the range'**
  String get aboveRange;

  /// No description provided for @belowRange.
  ///
  /// In en, this message translates to:
  /// **'below the range'**
  String get belowRange;

  /// No description provided for @notDiagnosis.
  ///
  /// In en, this message translates to:
  /// **'This only compares numbers with their ranges. It is not a diagnosis, so discuss your results with a doctor.'**
  String get notDiagnosis;

  /// No description provided for @valuesNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Values you type stay on this page and are not saved.'**
  String get valuesNotSaved;

  /// No description provided for @badgeRange.
  ///
  /// In en, this message translates to:
  /// **'Range check'**
  String get badgeRange;
}

class _L10nDelegate extends LocalizationsDelegate<L10n> {
  const _L10nDelegate();

  @override
  Future<L10n> load(Locale locale) {
    return SynchronousFuture<L10n>(lookupL10n(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_L10nDelegate old) => false;
}

L10n lookupL10n(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return L10nAr();
    case 'en':
      return L10nEn();
  }

  throw FlutterError(
    'L10n.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
