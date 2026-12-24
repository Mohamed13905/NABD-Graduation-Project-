// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class L10nEn extends L10n {
  L10nEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'NABD';

  @override
  String get switchLanguage => 'التحويل إلى العربية';

  @override
  String get useLightMode => 'Use light mode';

  @override
  String get useDarkMode => 'Use dark mode';

  @override
  String get retry => 'Try again';

  @override
  String get cancel => 'Cancel';

  @override
  String get errorOffline =>
      'Could not reach the server. Check your connection and try again.';

  @override
  String get errorTimeout => 'The server took too long to answer. Try again.';

  @override
  String get errorUnauthorized => 'Your session has ended. Sign in again.';

  @override
  String get errorForbidden => 'You do not have access to this.';

  @override
  String get errorNotFound => 'This was not found.';

  @override
  String get errorConflict =>
      'Something changed in the meantime. Reload and try again.';

  @override
  String get errorValidation => 'Check what you entered and try again.';

  @override
  String get errorRateLimited =>
      'Too many requests. Wait a minute and try again.';

  @override
  String get errorUnavailable =>
      'The service is not available now. Try again later.';

  @override
  String get errorUnexpected => 'Something went wrong. Try again.';

  @override
  String get startupFailed => 'The app could not start.';

  @override
  String get menu => 'Menu';

  @override
  String get signOut => 'Sign out';

  @override
  String get errorBadLogin =>
      'The email or password is incorrect, or there were too many attempts. Wait 15 minutes or reset your password.';

  @override
  String get errorBadCode => 'The code is incorrect or has expired.';

  @override
  String get errorUnconfirmed =>
      'This email is not confirmed yet. Create the account again with the same email to get a new code.';

  @override
  String get errorInactive => 'This account is not active. Contact the clinic.';

  @override
  String get errorClinicNotFound => 'There is no active clinic with this code.';

  @override
  String get chooseClinic => 'Choose your clinic';

  @override
  String get chooseClinicLead =>
      'Enter the code your clinic gave you, or continue with the clinic below.';

  @override
  String get clinicCode => 'Clinic code';

  @override
  String get clinicCodeInvalid =>
      'Use lowercase English letters, digits, dashes or underscores';

  @override
  String get findClinic => 'Find clinic';

  @override
  String get changeClinic => 'Change clinic';

  @override
  String get welcomeBack => 'Welcome back!';

  @override
  String get loginLead => 'Sign in to continue';

  @override
  String get signIn => 'Sign in';

  @override
  String get email => 'Email address';

  @override
  String get emailInvalid => 'Enter a valid email address';

  @override
  String get password => 'Password';

  @override
  String get passwordRequired => 'Enter your password';

  @override
  String get passwordWeak =>
      'Use at least 8 characters, with a letter and a number';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get forgotPassword => 'Forgot password?';

  @override
  String get noAccount => 'Don’t have an account?';

  @override
  String get haveAccount => 'Already have an account?';

  @override
  String get createAccount => 'Create account';

  @override
  String get registerLead => 'Register as a patient to continue';

  @override
  String get fullName => 'Full name';

  @override
  String get fullNameRequired => 'Full name is required';

  @override
  String get gender => 'Gender';

  @override
  String get male => 'Male';

  @override
  String get female => 'Female';

  @override
  String get genderRequired => 'Select gender';

  @override
  String get dateOfBirth => 'Date of birth';

  @override
  String get dateOfBirthRequired => 'Date of birth is required';

  @override
  String get confirmEmail => 'Confirm your email';

  @override
  String get confirm => 'Confirm';

  @override
  String get changeEmail => 'Change email';

  @override
  String get code => '6-digit code';

  @override
  String get sendNewCode => 'Send a new code';

  @override
  String get resetPassword => 'Reset your password';

  @override
  String get resetLead => 'Enter your email and we’ll send you a code.';

  @override
  String get sendCode => 'Send code';

  @override
  String get newPassword => 'New password';

  @override
  String get changePassword => 'Change password';

  @override
  String get passwordChanged => 'Password changed. Sign in with the new one.';

  @override
  String get yourSpecialties => 'Your specialties';

  @override
  String get staffTitle => 'Use the NABD website';

  @override
  String get staffBody =>
      'Manage the clinic from the website. Here you can follow its figures.';

  @override
  String codeSentTo(String email) {
    return 'Enter the code we sent to $email. It expires in 10 minutes.';
  }

  @override
  String resetSentTo(String email) {
    return 'If an account exists for $email, we sent it a code.';
  }

  @override
  String sendNewCodeIn(int seconds) {
    return 'Send a new code in $seconds s';
  }

  @override
  String continueWith(String clinic) {
    return 'Continue with $clinic';
  }

  @override
  String hello(String name) {
    return 'Hello, $name';
  }

  @override
  String demoCode(String code) {
    return 'Demo data sends no email. Use $code.';
  }

  @override
  String demoAccounts(String password) {
    return 'Demo data: patient@nabd.test, sara@nabd.test or mariam@nabd.test, with the password $password';
  }

  @override
  String get triageTitle => 'NABD AI';

  @override
  String get triageCard =>
      'Describe your symptoms. A doctor reviews every conversation.';

  @override
  String get newConversation => 'New conversation';

  @override
  String get previousChats => 'Previous chats';

  @override
  String get noConversations => 'No conversations yet';

  @override
  String get chooseTriageSpecialty => 'Choose a specialty to start';

  @override
  String get specialtyFixed =>
      'The specialty stays the same for the whole conversation.';

  @override
  String get triageConsent =>
      'I agree that an AI service processes my messages, and that a doctor reviews them.';

  @override
  String get noAiSpecialties => 'No specialty offers AI chat now.';

  @override
  String get emergencyBar =>
      'Emergency? Call 123 now. This assistant does not diagnose.';

  @override
  String get emergencyTitle => 'Warning signs found';

  @override
  String get emergencyBody =>
      'Call 123 or go to the nearest emergency room now. Do not wait for the doctor’s reply. Our medical team has been alerted.';

  @override
  String get call123 => 'Call 123';

  @override
  String get callClinic => 'Call the clinic';

  @override
  String get understood => 'I understand';

  @override
  String get chatStopped =>
      'This chat has stopped because of a possible emergency.';

  @override
  String get askAi => 'Describe your symptoms…';

  @override
  String get send => 'Send';

  @override
  String get attach => 'Attach a file';

  @override
  String get removeFile => 'Remove file';

  @override
  String get takePhoto => 'Take a photo';

  @override
  String get choosePhoto => 'Choose a photo';

  @override
  String get choosePdf => 'Choose a PDF';

  @override
  String get aiThinking => 'NABD AI is writing. This can take up to a minute.';

  @override
  String get aiMissed =>
      'Your message was saved, but NABD AI did not answer. Try again, keep writing or end the conversation.';

  @override
  String get delete => 'Delete';

  @override
  String get aiDisclaimer =>
      'AI can make mistakes and never replaces a doctor.';

  @override
  String get assessmentReady =>
      'A preliminary assessment is ready for the doctor. End the conversation to send it for review.';

  @override
  String get otherSpecialty => 'Choose another specialty';

  @override
  String get endConversation => 'End conversation';

  @override
  String get endQuestion => 'End this conversation?';

  @override
  String get endBody =>
      'You will not be able to send more messages. It will be sent to a doctor for review and stay in your previous chats.';

  @override
  String get keepChatting => 'Keep chatting';

  @override
  String get endedTitle =>
      'This conversation has ended and was sent for medical review.';

  @override
  String get endedBody =>
      'A doctor will review it. You will see the result here.';

  @override
  String get quickChestPain => 'Chest pain';

  @override
  String get quickHeadache => 'Headache';

  @override
  String get quickSince => 'Since 3 days';

  @override
  String get quickNoAllergies => 'No allergies';

  @override
  String get statusInProgress => 'In progress';

  @override
  String get statusPending => 'Awaiting doctor review';

  @override
  String get statusConfirmed => 'Confirmed by doctor';

  @override
  String get statusEdited => 'Edited by doctor';

  @override
  String get statusRequired => 'Appointment required';

  @override
  String get statusAppointmentPending => 'Appointment pending';

  @override
  String get statusAppointmentConfirmed => 'Appointment confirmed';

  @override
  String get doctorReview => 'Doctor’s review';

  @override
  String get doctorResponse => 'Doctor’s response';

  @override
  String get confirmedResponse => 'Response confirmed by the doctor';

  @override
  String get noticeConfirmed =>
      'Your conversation has been reviewed by the doctor. The doctor has confirmed the information and guidance provided by NABD AI.';

  @override
  String get noticeEdited =>
      'Your conversation has been reviewed by the doctor. Please find the doctor\'s updated response below.';

  @override
  String get noticeRequired =>
      'After reviewing your conversation, the doctor recommends scheduling an appointment to evaluate your condition.';

  @override
  String get noticePending =>
      'Your appointment request was received. It is confirmed once the clinic confirms availability and payment.';

  @override
  String get noticeAppointment => 'Your appointment is confirmed.';

  @override
  String get errorEnded => 'This conversation has ended. Start a new one.';

  @override
  String get errorAiUnavailable =>
      'AI chat is not available for this specialty.';

  @override
  String get errorFileType => 'Choose a JPG, PNG or WebP image, or a PDF file.';

  @override
  String get errorFileSize => 'The file must be at most 10 MB.';

  @override
  String get errorPicker =>
      'Could not open the file. Check the app’s permissions.';

  @override
  String dutyOpen(String specialty, String time) {
    return '$specialty is open now, until $time. Still call 123 first.';
  }

  @override
  String dutyClosed(String specialty, String day, String time) {
    return '$specialty is closed now and opens on $day at $time. Do not wait for it.';
  }

  @override
  String dutyNone(String specialty) {
    return 'No working hours are listed for $specialty. Do not wait for it.';
  }

  @override
  String get reviewsTitle => 'AI Review';

  @override
  String get reviewsCard => 'Conversations waiting for your decision';

  @override
  String get filterAll => 'All';

  @override
  String get reviewsEmpty => 'Nothing to review.';

  @override
  String get reviewsInProgress =>
      'Chats in progress are private. They appear here once the patient ends them.';

  @override
  String get tabSummary => 'Summary';

  @override
  String get tabTranscript => 'Transcript';

  @override
  String get urgencyUrgent => 'Urgent';

  @override
  String get urgencyEmergency => 'Emergency';

  @override
  String get warningSigns => 'Warning signs and risk indicators';

  @override
  String get emergencyWaiting =>
      'The patient was told to call 123. If nobody confirms within five minutes, the admins are alerted again.';

  @override
  String get acknowledge => 'I have seen this';

  @override
  String get acknowledged => 'A staff member has seen this emergency.';

  @override
  String get aiWritten => 'Written by AI. Check it against the transcript.';

  @override
  String get summaryMissing =>
      'The AI summary is not ready. Pull down to check again, or decide from the transcript.';

  @override
  String get aiSummary => 'AI summary';

  @override
  String get aiAssessment => 'AI preliminary assessment';

  @override
  String get symptoms => 'Symptoms';

  @override
  String get medicalHistory => 'Medical history';

  @override
  String get patientAnswers => 'Patient’s answers';

  @override
  String get measurements => 'Measurements';

  @override
  String get recommendations => 'AI recommendations';

  @override
  String get aiResponse => 'Original AI response (for the patient)';

  @override
  String get sources => 'Sources';

  @override
  String get patient => 'Patient';

  @override
  String get hiddenFromPatient => 'Assessment, hidden from the patient';

  @override
  String get doctorDecision => 'Doctor decision';

  @override
  String get decidedConfirm => 'Confirmed the AI response';

  @override
  String get decidedEdit => 'Edited the AI response';

  @override
  String get decidedAppointment => 'Requested an appointment';

  @override
  String get decidedByYou => 'By you';

  @override
  String get decidedByOther => 'By another doctor';

  @override
  String get reasonStaffOnly => 'Reason for the appointment (staff only)';

  @override
  String get editedResponse => 'Doctor’s response, sent to the patient';

  @override
  String get actionConfirm => 'Confirm AI response';

  @override
  String get actionEdit => 'Edit';

  @override
  String get actionAppointment => 'Request appointment';

  @override
  String get confirmExplain =>
      'The patient receives this text exactly as written.';

  @override
  String get originalNotSent =>
      'Original AI response (reference only, not sent)';

  @override
  String get yourResponse => 'Your response to the patient';

  @override
  String get patientNotified => 'The patient will be notified:';

  @override
  String get sendConfirm => 'Confirm and send';

  @override
  String get sendEdited => 'Send edited response';

  @override
  String get sendAppointment => 'Send appointment request';

  @override
  String get noAiResponse =>
      'There is no AI response to confirm. Write your own, or request an appointment.';

  @override
  String get decisionSent => 'Your decision was sent to the patient.';

  @override
  String get errorReviewStale =>
      'This review has changed. It is now up to date: check it, then try again.';

  @override
  String get errorReviewDecided => 'This review already has a decision.';

  @override
  String get errorReviewAssigned =>
      'This review is assigned to another doctor.';

  @override
  String reviewsWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count waiting',
      one: '1 waiting',
      zero: 'Nothing is waiting',
    );
    return '$_temp0';
  }

  @override
  String get appointmentsTitle => 'My appointments';

  @override
  String get appointmentsCard => 'Book a visit, pay, or change a time';

  @override
  String get bookTitle => 'Book an appointment';

  @override
  String get bookLinked =>
      'Your doctor asked to see you. This booking answers that request.';

  @override
  String get specialty => 'Specialty';

  @override
  String get branch => 'Branch';

  @override
  String get doctor => 'Doctor';

  @override
  String get day => 'Day';

  @override
  String get time => 'Time';

  @override
  String get noDoctors =>
      'No doctor sees patients here now. Try another branch.';

  @override
  String get noDays => 'This doctor has no free times now.';

  @override
  String get noTimes => 'No times left on this day. Choose another day.';

  @override
  String get clinicTimes =>
      'Times are on the clinic’s clock, which differs from your phone’s.';

  @override
  String get reserveTime => 'Reserve this time';

  @override
  String get total => 'Total';

  @override
  String get free => 'Free';

  @override
  String get payTitle => 'Payment';

  @override
  String get payMethod => 'Payment method';

  @override
  String get payCard => 'Credit or debit card';

  @override
  String get payWallet => 'Mobile wallet';

  @override
  String get payNoMethods =>
      'Online payment is not available now. Contact the clinic to book.';

  @override
  String get payRule =>
      'The appointment is confirmed only after the clinic’s system receives the payment.';

  @override
  String get confirmBooking => 'Confirm booking';

  @override
  String get phone => 'Phone number';

  @override
  String get phoneNeeded =>
      'The payment company needs your phone number. It is saved in your profile.';

  @override
  String get phoneInvalid => 'Enter a valid phone number.';

  @override
  String get saveAndPay => 'Save and pay';

  @override
  String get otherTime => 'Choose another time';

  @override
  String get holdOver => 'This time is no longer reserved.';

  @override
  String get securePayment => 'Secure payment';

  @override
  String get paymentWaiting => 'Waiting for the payment result…';

  @override
  String get paymentWaitingBody =>
      'This page updates by itself. You can also leave, and find the result in your appointments.';

  @override
  String get openPayment => 'Open the payment page';

  @override
  String get notPaidOther => 'I have not paid. Choose another way';

  @override
  String get bookingConfirmed => 'Booking confirmed';

  @override
  String get paymentFailed => 'Payment did not go through';

  @override
  String get paymentFailedBody =>
      'Your appointment is not confirmed. You can try again.';

  @override
  String get paidTooLate =>
      'Your payment arrived, but the time could not be booked';

  @override
  String get paidTooLateBody => 'The clinic will review the refund.';

  @override
  String get paymentRefunded => 'Your payment was refunded';

  @override
  String get upcoming => 'Upcoming';

  @override
  String get past => 'Past';

  @override
  String get waitingPayment => 'Waiting for payment';

  @override
  String get noAppointments => 'No appointments yet';

  @override
  String get completePayment => 'Complete payment';

  @override
  String get reschedule => 'Change time';

  @override
  String get moveHere => 'Move to this time';

  @override
  String get moved => 'Your appointment was moved.';

  @override
  String get cancelAppointment => 'Cancel appointment';

  @override
  String get cancelQuestion => 'Cancel this appointment?';

  @override
  String get cancelBody =>
      'Someone else can take the time. If you paid, the clinic reviews the refund.';

  @override
  String get keepIt => 'Keep it';

  @override
  String get visitCompleted => 'Completed';

  @override
  String get visitNoShow => 'Missed';

  @override
  String get visitCancelled => 'Cancelled';

  @override
  String get visitExpired => 'Expired';

  @override
  String get demoPayment => 'Demo payment page';

  @override
  String get demoPaymentBody =>
      'Paymob’s secure page opens here in the real system. No money is charged.';

  @override
  String get demoPay => 'Simulate successful payment';

  @override
  String get demoFail => 'Simulate failed payment';

  @override
  String get errorSlotTaken => 'This time was just taken. Choose another one.';

  @override
  String get errorPatientBusy =>
      'You already have an appointment at this time.';

  @override
  String get errorInQueue => 'You are already in the queue for this visit.';

  @override
  String get errorClosed => 'This appointment can no longer be changed.';

  @override
  String get errorHoldExpired =>
      'Your reservation has expired. Choose a time again.';

  @override
  String get errorNotBookable => 'This specialty does not take bookings now.';

  @override
  String get errorPayment =>
      'The payment service is not available now. Try again.';

  @override
  String get errorNoRequest => 'Your doctor’s request already has a booking.';

  @override
  String heldUntil(String time) {
    return 'Reserved for you until $time';
  }

  @override
  String pay(String amount) {
    return 'Pay $amount';
  }

  @override
  String get messagesTitle => 'Messages';

  @override
  String get messagesCardPatient => 'Write to a doctor you have a visit with';

  @override
  String get messagesCardDoctor => 'Answer your patients';

  @override
  String get noThreadsPatient => 'Book an appointment to message a doctor.';

  @override
  String get noThreadsDoctor =>
      'No messages yet. Patients with a visit appear here.';

  @override
  String get searchName => 'Search by name';

  @override
  String get noMatches => 'No matching conversations';

  @override
  String get noMessages => 'No messages yet.';

  @override
  String get firstMessage => 'No messages yet. Write the first one.';

  @override
  String get writeMessage => 'Write a message…';

  @override
  String get you => 'You:';

  @override
  String get photo => 'Photo';

  @override
  String get voiceNote => 'Voice note';

  @override
  String get video => 'Video';

  @override
  String get yesterday => 'Yesterday';

  @override
  String get receiptSent => 'Sent';

  @override
  String get receiptDelivered => 'Delivered';

  @override
  String get receiptRead => 'Read';

  @override
  String get sending => 'Sending…';

  @override
  String get doctorEmergencyTitle => 'Emergency in your specialty';

  @override
  String get doctorEmergencyBody =>
      'The AI chat found a danger sign and told the patient to call 123. Please review it now.';

  @override
  String get openReview => 'Open the review';

  @override
  String get later => 'Later';

  @override
  String get errorThread => 'You cannot message this person.';

  @override
  String get errorNoApp => 'No app on this phone can open this file.';

  @override
  String messagesUnread(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count unread messages',
      one: '$count unread message',
      zero: 'No unread messages',
    );
    return '$_temp0';
  }

  @override
  String get physioTitle => 'Smart Physical Therapy';

  @override
  String get physioEntry =>
      'Do your prescribed exercises with the camera guide';

  @override
  String get physioExercises => 'Prescribed exercises';

  @override
  String get physioNoExercises => 'Your therapist has not added exercises yet.';

  @override
  String get physioHistory => 'My sessions';

  @override
  String get physioNoSessions => 'No sessions yet.';

  @override
  String get physioAwaiting => 'Awaiting review';

  @override
  String get physioReviewed => 'Reviewed by your therapist';

  @override
  String get physioReviewedShort => 'Reviewed';

  @override
  String get physioStart => 'Start with the camera';

  @override
  String get physioNoCamera =>
      'The camera guide is not available for this exercise. Log it by hand below.';

  @override
  String get physioPrivacy =>
      'The video stays on this phone. Only the measured angles are sent to your therapist.';

  @override
  String get physioSafety =>
      'A guide, not a medical assessment. Stop if you feel pain or dizziness.';

  @override
  String get physioFacing =>
      'Lean the phone upright and step back until your body is in the picture. Face the camera.';

  @override
  String get physioSideOn =>
      'Lean the phone upright and step back until your body is in the picture. Stand or sit side-on to the camera.';

  @override
  String get physioLog => 'Log this session';

  @override
  String get setsDone => 'Sets done';

  @override
  String get repsDone => 'Reps done, in total';

  @override
  String get sets => 'Sets';

  @override
  String get reps => 'Reps in each set';

  @override
  String get painQuestion =>
      'Pain during the exercise, from 0 (none) to 10 (worst)';

  @override
  String get painStrong =>
      'That is strong pain. Stop this exercise and contact your therapist.';

  @override
  String get physioSave => 'Save session';

  @override
  String get physioSaved => 'Session saved for your therapist';

  @override
  String get removeCameraResult => 'Remove the camera result';

  @override
  String get finish => 'Finish';

  @override
  String get pause => 'Pause';

  @override
  String get resume => 'Continue';

  @override
  String get switchCamera => 'Switch camera';

  @override
  String get sampleMotion => 'Sample motion, not your camera';

  @override
  String get cueInView => 'Step back until your whole body is in the picture';

  @override
  String get cueStart => 'Get into the starting position';

  @override
  String get cueReady => 'Ready. Start slowly';

  @override
  String get cueFurther => 'A little further';

  @override
  String get cueReturn => 'Good. Now go back slowly';

  @override
  String get cueTooFar => 'That is too far. Go back slowly';

  @override
  String get cueGood => 'Good rep';

  @override
  String get cueShort => 'Go further next time';

  @override
  String get cueOver => 'Do not go so far next time';

  @override
  String get cueSlower => 'Move more slowly';

  @override
  String get cueSetDone => 'Set done. Take a short rest';

  @override
  String get cueAllDone => 'All sets done. Well done!';

  @override
  String get cuePaused => 'Paused';

  @override
  String get tabSessions => 'Sessions';

  @override
  String get tabExercises => 'Exercises';

  @override
  String get commentOptional => 'Comment (optional)';

  @override
  String get confirmReviewed => 'Confirm reviewed';

  @override
  String get prescribe => 'Prescribe an exercise';

  @override
  String get prescribeAction => 'Prescribe';

  @override
  String get prescribed => 'Exercise prescribed';

  @override
  String get prescribeRule =>
      'Prescribing the same exercise again replaces it.';

  @override
  String get patientLabel => 'Patient';

  @override
  String get exerciseLabel => 'Exercise';

  @override
  String get noPatients => 'No patients yet.';

  @override
  String get noPrescriptions => 'No exercises prescribed yet.';

  @override
  String get byHand => 'Logged by hand';

  @override
  String get errorPhysioBooking => 'Book a physical therapy appointment first.';

  @override
  String get errorPhysioTherapist =>
      'Only physical therapy doctors can do this.';

  @override
  String get errorPhysioPatient =>
      'This patient has no physical therapy visit yet.';

  @override
  String get errorPhysioInactive =>
      'This exercise is no longer prescribed to you.';

  @override
  String get errorPhysioConfirmed => 'This session was already reviewed.';

  @override
  String get errorCameraDenied =>
      'The camera is not allowed. Allow it in the phone’s settings, or log the session by hand.';

  @override
  String get errorCamera =>
      'The camera cannot be used now. You can log the session by hand.';

  @override
  String physioPlan(int sets, int reps) {
    return '$sets sets × $reps reps';
  }

  @override
  String physioDone(int sets, int reps, int pain) {
    return '$sets sets, $reps reps, pain $pain/10';
  }

  @override
  String physioForm(int percent) {
    return 'Good form in $percent% of reps';
  }

  @override
  String cameraResult(int reps, int good) {
    return 'The camera counted $reps reps, $good with good form.';
  }

  @override
  String setOf(int set, int sets) {
    return 'Set $set of $sets';
  }

  @override
  String numberRange(int min, int max) {
    return 'Enter a number from $min to $max.';
  }

  @override
  String physioWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sessions to review',
      one: '1 session to review',
      zero: 'No sessions to review',
    );
    return '$_temp0';
  }

  @override
  String get myFigures => 'My figures';

  @override
  String get myFiguresCard => 'Your visits and AI reviews';

  @override
  String get clinicFigures => 'Clinic figures';

  @override
  String get clinicFiguresCard => 'Visits, revenue and the Power BI report';

  @override
  String get visitsToday => 'Visits today';

  @override
  String get visits => 'Visits';

  @override
  String get attended => 'Attended';

  @override
  String get noShows => 'No-shows';

  @override
  String get cancelledVisits => 'Cancelled';

  @override
  String get revenue => 'Revenue';

  @override
  String get reviewedByMe => 'Reviewed by you';

  @override
  String get waitingForReview => 'Waiting for review';

  @override
  String get now => 'Now';

  @override
  String get visitsPerDay => 'Visits per day';

  @override
  String get visitsPerWeek => 'Visits per week';

  @override
  String get noVisitsInPeriod => 'No visits in this period.';

  @override
  String get showNumbers => 'Show the numbers';

  @override
  String get figuresNote =>
      'Days follow the clinic’s calendar. Visits include cancelled ones and those not closed yet.';

  @override
  String get reportTitle => 'Power BI report';

  @override
  String get reportBody => 'Open the full report';

  @override
  String get reportMissing =>
      'Not set up yet. Add its link on the NABD website.';

  @override
  String get refresh => 'Refresh';

  @override
  String get waitingToSend =>
      'Not sent yet. It will be sent when you are back online.';

  @override
  String get waitingEmergency =>
      'If this is an emergency, do not wait. Call 123 now.';

  @override
  String get sendNow => 'Send now';

  @override
  String get signOutUnsentTitle => 'Sign out with unsent messages?';

  @override
  String get signOutUnsent =>
      'Your waiting messages will be deleted from this phone.';

  @override
  String lastDays(int count) {
    return '$count days';
  }

  @override
  String ofExpected(int percent) {
    return '$percent% of expected';
  }

  @override
  String weekFrom(String day) {
    return 'Week from $day';
  }

  @override
  String visitCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count visits',
      one: '1 visit',
      zero: 'No visits',
    );
    return '$_temp0';
  }

  @override
  String messagesWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages are waiting to be sent.',
      one: '1 message is waiting to be sent.',
    );
    return '$_temp0';
  }
}
