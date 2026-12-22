/*
  NABD Power BI: the three reporting views.

  Run against the NABD database (the one the API uses). Safe to run again: each view is CREATE OR ALTER.
  The views only read. They never change application data.

  Cleaning rules applied here (details in README.md, section 2):
    R1  Tenant scope     Every row carries TenantId, ClinicSlug and ClinicName. Only active clinics are included.
                         Power BI filters by ClinicSlug (and by Row-Level Security when several clinics share a report).
    R2  Local time       The database stores UTC. Every date, hour and weekday here is in the clinic's own time zone
                         (Tenants.TimeZoneId; Africa/Cairo maps to Windows "Egypt Standard Time", which follows Egypt's summer time).
    R3  Status words     Stored values are snake_case. They are kept, plus readable labels and 0/1 flags for counting.
    R4  NULLs            Text: NULL or blank becomes 'Not stated'. Money: NULL becomes 0. Durations that would be negative
                         (bad clocks, edited rows) become NULL so they never distort averages.
    R5  Deduplication    Operations: one row per appointment; several Paymob attempts are collapsed into counts and
                         one final status (refunded > paid > pending > failed).
                         AI: one row per conversation; review and messages are pre-aggregated.
                         Symptoms: one row per conversation and normalised symptom, so a symptom repeated by the AI counts once.
    R6  Safe division    No view divides. Each exposes numerator and denominator flags (IsBooking, IsPastVisit,
                         RoutingEvaluable, IsDecided ...). DAX divides with DIVIDE(), which returns BLANK instead of an error.
    R7  Bookings         A booking is an appointment that was confirmed at least once (ConfirmedAt IS NOT NULL).
                         Holds that expired before payment are kept (for payment analysis) but flagged IsBooking = 0.
*/

-------------------------------------------------------------------------------
-- 1) Operations and revenue: one row per appointment
-------------------------------------------------------------------------------
CREATE OR ALTER VIEW dbo.vw_Nabd_Operations_Revenue
AS
WITH Pay AS (
    SELECT p.TenantId, p.AppointmentId,
           COUNT(*)                                                                        AS PaymentAttempts,
           SUM(CASE WHEN p.Status IN ('paid', 'refunded') THEN 1 ELSE 0 END)               AS SuccessfulAttempts,
           SUM(CASE WHEN p.Status = 'failed' THEN 1 ELSE 0 END)                            AS FailedAttempts,
           SUM(CASE WHEN p.Status IN ('paid', 'refunded') THEN ISNULL(p.Amount_Amount, 0) ELSE 0 END) AS CapturedAmount,
           SUM(CASE WHEN p.Status = 'refunded' THEN ISNULL(p.Amount_Amount, 0) ELSE 0 END) AS RefundedAmount,
           MAX(p.PaidAt)                                                                   AS PaidAtUtc,
           MAX(p.RefundedAt)                                                               AS RefundedAtUtc
    FROM dbo.Payments p
    GROUP BY p.TenantId, p.AppointmentId
),
FinalPay AS (
    SELECT p.AppointmentId, p.Status, p.Method,
           ROW_NUMBER() OVER (PARTITION BY p.AppointmentId
                              ORDER BY CASE p.Status WHEN 'refunded' THEN 0 WHEN 'paid' THEN 1 WHEN 'pending' THEN 2 ELSE 3 END,
                                       p.CreatedAt DESC) AS rn
    FROM dbo.Payments p
),
Base AS (
    SELECT a.*,
           t.Slug AS ClinicSlug, t.Name_En AS ClinicNameEn, t.Name_Ar AS ClinicNameAr,
           CASE t.TimeZoneId WHEN 'Africa/Cairo' THEN 'Egypt Standard Time' ELSE 'UTC' END AS WinZone
    FROM dbo.Appointments a
    JOIN dbo.Tenants t ON t.Id = a.TenantId AND t.IsActive = 1
)
SELECT
    b.TenantId, b.ClinicSlug, b.ClinicNameEn, b.ClinicNameAr,
    b.Id                                  AS AppointmentId,
    b.PatientId,
    b.DoctorId,
    d.Name_En                             AS DoctorNameEn,
    d.Name_Ar                             AS DoctorNameAr,
    b.SpecialtyId,
    s.[Key]                               AS SpecialtyKey,
    s.Name_En                             AS SpecialtyNameEn,
    s.Name_Ar                             AS SpecialtyNameAr,
    br.Name_En                            AS BranchNameEn,
    br.Name_Ar                            AS BranchNameAr,
    lt.VisitLocal                         AS VisitStartLocal,
    CAST(lt.VisitLocal AS date)           AS VisitDate,
    DATEFROMPARTS(YEAR(lt.VisitLocal), MONTH(lt.VisitLocal), 1) AS VisitMonth,
    DATEPART(hour, lt.VisitLocal)         AS VisitHour,
    -- 1 = Saturday ... 7 = Friday, the Egyptian working week. Independent of SET DATEFIRST.
    (DATEDIFF(day, '19000106', CAST(lt.VisitLocal AS date)) % 7) + 1 AS WeekdayNumber,
    CHOOSE((DATEDIFF(day, '19000106', CAST(lt.VisitLocal AS date)) % 7) + 1,
           'Saturday', 'Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday') AS WeekdayName,
    CAST(lt.BookedLocal AS date)          AS BookedOnDate,
    CASE WHEN DATEDIFF(hour, b.CreatedAt, b.StartsAt) < 0 THEN NULL
         ELSE DATEDIFF(hour, b.CreatedAt, b.StartsAt) / 24.0 END AS LeadTimeDays,
    b.Status                              AS AppointmentStatus,
    CASE b.Status WHEN 'completed' THEN 'Completed' WHEN 'no_show' THEN 'No-show' WHEN 'cancelled' THEN 'Cancelled'
                  WHEN 'confirmed' THEN 'Upcoming' WHEN 'held' THEN 'Awaiting payment' WHEN 'expired' THEN 'Hold expired'
                  ELSE 'Unknown' END      AS AppointmentStatusLabel,
    CASE WHEN b.ConfirmedAt IS NOT NULL THEN 1 ELSE 0 END                              AS IsBooking,
    CASE WHEN b.Status = 'cancelled' AND b.ConfirmedAt IS NOT NULL THEN 1 ELSE 0 END   AS IsCancelled,
    CASE WHEN b.Status = 'no_show' THEN 1 ELSE 0 END                                   AS IsNoShow,
    CASE WHEN b.Status = 'completed' THEN 1 ELSE 0 END                                 AS IsAttended,
    CASE WHEN b.Status IN ('completed', 'no_show') THEN 1 ELSE 0 END                   AS IsPastVisit,
    CASE WHEN b.Status <> 'cancelled' THEN NULL
         WHEN NULLIF(LTRIM(RTRIM(b.CancellationReason)), '') IS NULL THEN 'Not stated'
         WHEN b.CancellationReason LIKE '%schedul%' OR b.CancellationReason LIKE N'%ميعاد%' OR b.CancellationReason LIKE N'%موعد%' THEN 'Schedule conflict'
         WHEN b.CancellationReason LIKE '%better%' OR b.CancellationReason LIKE '%feel%' OR b.CancellationReason LIKE N'%تحسن%' THEN 'Feeling better'
         WHEN b.CancellationReason LIKE '%travel%' OR b.CancellationReason LIKE N'%سفر%' THEN 'Travelling'
         WHEN b.CancellationReason LIKE '%cost%' OR b.CancellationReason LIKE '%price%' OR b.CancellationReason LIKE N'%سعر%' THEN 'Cost'
         WHEN b.CancellationReason LIKE '%another%' OR b.CancellationReason LIKE '%other doctor%' OR b.CancellationReason LIKE N'%دكتور تاني%' THEN 'Chose another doctor'
         WHEN b.CancellationReason LIKE '%clinic%' OR b.CancellationReason LIKE '%doctor unavailable%' THEN 'Clinic cancelled'
         ELSE 'Other' END                 AS CancellationReason,
    ISNULL(b.Fee_Amount, 0)               AS Fee,
    b.Fee_Currency                        AS Currency,
    CASE WHEN ISNULL(b.Fee_Amount, 0) = 0 THEN 1 ELSE 0 END                            AS IsFreeVisit,
    ISNULL(p.PaymentAttempts, 0)          AS PaymentAttempts,
    ISNULL(p.SuccessfulAttempts, 0)       AS SuccessfulAttempts,
    ISNULL(p.FailedAttempts, 0)           AS FailedAttempts,
    CASE WHEN ISNULL(b.Fee_Amount, 0) = 0 THEN 'free'
         WHEN fp.Status IS NULL THEN 'none'
         ELSE fp.Status END               AS FinalPaymentStatus,
    CASE WHEN ISNULL(b.Fee_Amount, 0) = 0 THEN 'Free visit'
         WHEN fp.Status IS NULL THEN 'No payment'
         WHEN fp.Status = 'paid' THEN 'Paid' WHEN fp.Status = 'refunded' THEN 'Refunded'
         WHEN fp.Status = 'failed' THEN 'Failed' ELSE 'Pending' END AS FinalPaymentStatusLabel,
    ISNULL(fp.Method, 'none')             AS PaymentMethod,
    ISNULL(p.CapturedAmount, 0)           AS GrossRevenue,
    ISNULL(p.RefundedAmount, 0)           AS RefundedAmount,
    ISNULL(p.CapturedAmount, 0) - ISNULL(p.RefundedAmount, 0) AS NetRevenue,
    b.ConversationId                      AS LinkedConversationId
FROM Base b
CROSS APPLY (SELECT
    CAST(CAST(b.StartsAt  AS datetime2(0)) AT TIME ZONE 'UTC' AT TIME ZONE b.WinZone AS datetime2(0)) AS VisitLocal,
    CAST(CAST(b.CreatedAt AS datetime2(0)) AT TIME ZONE 'UTC' AT TIME ZONE b.WinZone AS datetime2(0)) AS BookedLocal) lt
JOIN dbo.Doctors d          ON d.Id = b.DoctorId AND d.TenantId = b.TenantId
JOIN dbo.Specialties s      ON s.Id = b.SpecialtyId AND s.TenantId = b.TenantId
LEFT JOIN dbo.Branches br   ON br.Id = b.BranchId AND br.TenantId = b.TenantId
LEFT JOIN Pay p             ON p.AppointmentId = b.Id AND p.TenantId = b.TenantId
LEFT JOIN FinalPay fp       ON fp.AppointmentId = b.Id AND fp.rn = 1;
GO

-------------------------------------------------------------------------------
-- 2) AI triage and doctor review: one row per conversation
--
-- Routing: NABD has no "recommended specialty". The patient chooses the specialty, the chat is locked to it,
-- and the API refuses to book a different specialty from a conversation (conversation.appointment_mismatch),
-- so "booked specialty = chat specialty" is always true and measures nothing.
-- What does measure routing is the specialty-locked RAG itself: when a complaint belongs to another specialty
-- it answers out_of_scope. A conversation counts as correctly routed when the AI answered at least once and
-- never had to say out_of_scope.
-------------------------------------------------------------------------------
CREATE OR ALTER VIEW dbo.vw_Nabd_AI_Triage_Performance
AS
WITH Msg AS (
    SELECT m.ConversationId,
           SUM(CASE WHEN m.Role = 'assistant' THEN 1 ELSE 0 END)                               AS AiReplies,
           SUM(CASE WHEN m.Role = 'assistant' AND m.Kind = 'out_of_scope' THEN 1 ELSE 0 END)    AS OutOfScopeReplies,
           SUM(CASE WHEN m.Role = 'assistant' AND m.Kind = 'no_knowledge' THEN 1 ELSE 0 END)    AS NoKnowledgeReplies,
           SUM(CASE WHEN m.Role = 'patient' THEN 1 ELSE 0 END)                                 AS PatientMessages
    FROM dbo.ConversationMessages m
    GROUP BY m.ConversationId
),
Booked AS (  -- the appointment a conversation led to, from either side of the link
    SELECT a.ConversationId, a.Id AS AppointmentId, a.Status, a.SpecialtyId,
           ROW_NUMBER() OVER (PARTITION BY a.ConversationId ORDER BY CASE WHEN a.ConfirmedAt IS NULL THEN 1 ELSE 0 END, a.CreatedAt) AS rn
    FROM dbo.Appointments a
    WHERE a.ConversationId IS NOT NULL
),
Base AS (
    SELECT c.*, t.Slug AS ClinicSlug, t.Name_En AS ClinicNameEn, t.Name_Ar AS ClinicNameAr,
           CASE t.TimeZoneId WHEN 'Africa/Cairo' THEN 'Egypt Standard Time' ELSE 'UTC' END AS WinZone
    FROM dbo.Conversations c
    JOIN dbo.Tenants t ON t.Id = c.TenantId AND t.IsActive = 1
)
SELECT
    c.TenantId, c.ClinicSlug, c.ClinicNameEn, c.ClinicNameAr,
    c.Id                                   AS ConversationId,
    c.PatientId,
    c.SpecialtyId,
    ISNULL(s.[Key], c.SpecialtyKey)        AS SpecialtyKey,
    ISNULL(s.Name_En, c.SpecialtyName_En)  AS SpecialtyNameEn,
    ISNULL(s.Name_Ar, c.SpecialtyName_Ar)  AS SpecialtyNameAr,
    c.Language,
    lt.StartedLocal                        AS StartedAtLocal,
    CAST(lt.StartedLocal AS date)          AS StartDate,
    DATEFROMPARTS(YEAR(lt.StartedLocal), MONTH(lt.StartedLocal), 1) AS StartMonth,
    c.Status                               AS ConversationStatus,
    CASE WHEN c.Status = 'in_progress' THEN '1 Chatting'
         WHEN c.Status = 'pending_doctor_review' THEN '2 Awaiting doctor'
         WHEN c.Status IN ('confirmed', 'edited', 'appointment_required') THEN '3 Decided'
         WHEN c.Status IN ('appointment_pending', 'appointment_confirmed') THEN '4 Booked'
         ELSE '0 Unknown' END             AS FunnelStage,
    -- Decision from the review; the conversation status is the fallback for rows reviewed before Decision existed.
    COALESCE(CASE r.Decision WHEN 'confirm_ai_response' THEN 'confirmed'
                             WHEN 'edit_ai_response' THEN 'edited'
                             WHEN 'request_patient_appointment' THEN 'appointment_required' END,
             CASE WHEN c.Status IN ('confirmed', 'edited') THEN c.Status
                  WHEN c.Status IN ('appointment_required', 'appointment_pending', 'appointment_confirmed') THEN 'appointment_required' END,
             'not_decided')               AS ReviewDecision,
    CASE WHEN r.Decision IS NOT NULL OR c.Status IN ('confirmed', 'edited', 'appointment_required', 'appointment_pending', 'appointment_confirmed')
         THEN 1 ELSE 0 END                AS IsDecided,
    CASE WHEN c.EndedAt IS NOT NULL THEN 1 ELSE 0 END AS IsEnded,
    c.Urgency,
    CASE WHEN c.EmergencyRaisedAt IS NOT NULL THEN 1 ELSE 0 END AS IsEmergency,
    CASE WHEN c.EmergencyRaisedAt IS NULL OR c.EmergencyAcknowledgedAt IS NULL OR c.EmergencyAcknowledgedAt < c.EmergencyRaisedAt THEN NULL
         ELSE DATEDIFF(second, c.EmergencyRaisedAt, c.EmergencyAcknowledgedAt) / 60.0 END AS EmergencyAckMinutes,
    CASE WHEN r.ReviewedAt IS NULL OR c.EndedAt IS NULL OR r.ReviewedAt < c.EndedAt THEN NULL
         ELSE DATEDIFF(second, c.EndedAt, r.ReviewedAt) / 60.0 END AS ReviewTurnaroundMinutes,
    CASE WHEN r.Overview IS NOT NULL THEN 1 ELSE 0 END AS HasAiSummary,
    ISNULL(m.AiReplies, 0)                 AS AiReplies,
    ISNULL(m.OutOfScopeReplies, 0)         AS OutOfScopeReplies,
    ISNULL(m.NoKnowledgeReplies, 0)        AS NoKnowledgeReplies,
    ISNULL(m.PatientMessages, 0)           AS PatientMessages,
    CASE WHEN ISNULL(m.AiReplies, 0) > 0 THEN 1 ELSE 0 END AS RoutingEvaluable,
    CASE WHEN ISNULL(m.AiReplies, 0) > 0 AND ISNULL(m.OutOfScopeReplies, 0) = 0 THEN 1 ELSE 0 END AS IsCorrectlyRouted,
    COALESCE(c.AppointmentId, bk.AppointmentId) AS LinkedAppointmentId,
    CASE WHEN COALESCE(c.AppointmentId, bk.AppointmentId) IS NOT NULL THEN 1 ELSE 0 END AS LedToBooking,
    rd.Name_En                             AS ReviewedByDoctorEn,
    rd.Name_Ar                             AS ReviewedByDoctorAr
FROM Base c
CROSS APPLY (SELECT CAST(CAST(c.CreatedAt AS datetime2(0)) AT TIME ZONE 'UTC' AT TIME ZONE c.WinZone AS datetime2(0)) AS StartedLocal) lt
LEFT JOIN dbo.Specialties s          ON s.Id = c.SpecialtyId AND s.TenantId = c.TenantId
LEFT JOIN dbo.ConversationReviews r  ON r.ConversationId = c.Id AND r.TenantId = c.TenantId
LEFT JOIN dbo.Doctors rd             ON rd.Id = r.ReviewedByDoctorId AND rd.TenantId = c.TenantId
LEFT JOIN Msg m                      ON m.ConversationId = c.Id
LEFT JOIN Booked bk                  ON bk.ConversationId = c.Id AND bk.rn = 1;
GO

-------------------------------------------------------------------------------
-- 3) Common symptoms: one row per conversation and normalised symptom
--
-- Symptoms come from the AI summary (ConversationReviews.Symptoms, a JSON array of strings, Arabic or English).
-- Normalisation: trim, lower case, Arabic letter variants unified (أ إ آ -> ا, ة -> ه, ى -> ي), diacritics removed.
-- Known symptoms in either language map to one English and one Arabic label (SymptomGroup); anything new keeps
-- its own normalised text, so nothing is dropped. Add rows to the Vocabulary list as new symptoms appear.
-- Season follows Egypt: Winter Dec-Feb, Spring Mar-May, Summer Jun-Aug, Autumn Sep-Nov.
-------------------------------------------------------------------------------
CREATE OR ALTER VIEW dbo.vw_Nabd_Common_Symptoms
AS
WITH Vocabulary AS (
    SELECT v.Term, v.GroupEn, v.GroupAr FROM (VALUES
        (N'صداع', 'Headache', N'صداع'), (N'headache', 'Headache', N'صداع'),
        (N'دوخة', 'Dizziness', N'دوخة'), (N'dizziness', 'Dizziness', N'دوخة'),
        (N'إرهاق', 'Fatigue', N'إرهاق'), (N'fatigue', 'Fatigue', N'إرهاق'),
        (N'عطش شديد', 'Excessive thirst', N'عطش شديد'), (N'excessive thirst', 'Excessive thirst', N'عطش شديد'),
        (N'كثرة التبول', 'Frequent urination', N'كثرة التبول'), (N'frequent urination', 'Frequent urination', N'كثرة التبول'),
        (N'خفقان', 'Palpitations', N'خفقان'), (N'palpitations', 'Palpitations', N'خفقان'),
        (N'ارتفاع الضغط', 'High blood pressure', N'ارتفاع الضغط'), (N'high blood pressure', 'High blood pressure', N'ارتفاع الضغط'),
        (N'حكة', 'Itching', N'حكة'), (N'itching', 'Itching', N'حكة'),
        (N'طفح جلدي', 'Rash', N'طفح جلدي'), (N'rash', 'Rash', N'طفح جلدي'),
        (N'حب الشباب', 'Acne', N'حب الشباب'), (N'acne', 'Acne', N'حب الشباب'),
        (N'تساقط الشعر', 'Hair loss', N'تساقط الشعر'), (N'hair loss', 'Hair loss', N'تساقط الشعر'),
        (N'جفاف الجلد', 'Dry skin', N'جفاف الجلد'), (N'dry skin', 'Dry skin', N'جفاف الجلد'),
        (N'حروق الشمس', 'Sunburn', N'حروق الشمس'), (N'sunburn', 'Sunburn', N'حروق الشمس'),
        (N'التهاب الحلق', 'Sore throat', N'التهاب الحلق'), (N'sore throat', 'Sore throat', N'التهاب الحلق'),
        (N'احتقان الأنف', 'Nasal congestion', N'احتقان الأنف'), (N'nasal congestion', 'Nasal congestion', N'احتقان الأنف'),
        (N'ألم الأذن', 'Ear pain', N'ألم الأذن'), (N'ear pain', 'Ear pain', N'ألم الأذن'),
        (N'طنين', 'Tinnitus', N'طنين'), (N'tinnitus', 'Tinnitus', N'طنين'),
        (N'سعال', 'Cough', N'سعال'), (N'cough', 'Cough', N'سعال'),
        (N'حرارة', 'Fever', N'حرارة'), (N'fever', 'Fever', N'حرارة'),
        (N'ألم الركبة', 'Knee pain', N'ألم الركبة'), (N'knee pain', 'Knee pain', N'ألم الركبة'),
        (N'ألم أسفل الظهر', 'Lower back pain', N'ألم أسفل الظهر'), (N'lower back pain', 'Lower back pain', N'ألم أسفل الظهر'),
        (N'تيبس الرقبة', 'Neck stiffness', N'تيبس الرقبة'), (N'neck stiffness', 'Neck stiffness', N'تيبس الرقبة'),
        (N'ألم الكتف', 'Shoulder pain', N'ألم الكتف'), (N'shoulder pain', 'Shoulder pain', N'ألم الكتف'),
        (N'تورم المفصل', 'Joint swelling', N'تورم المفصل'), (N'joint swelling', 'Joint swelling', N'تورم المفصل'),
        (N'ضعف العضلات', 'Muscle weakness', N'ضعف العضلات'), (N'muscle weakness', 'Muscle weakness', N'ضعف العضلات'),
        (N'محدودية الحركة', 'Limited movement', N'محدودية الحركة'), (N'limited movement', 'Limited movement', N'محدودية الحركة'),
        (N'ألم في الصدر', 'Chest pain', N'ألم في الصدر'), (N'chest pain', 'Chest pain', N'ألم في الصدر')
    ) v(Term, GroupEn, GroupAr)
),
VocabularyKey AS (
    SELECT n.SymptomKey, v.GroupEn, v.GroupAr
    FROM Vocabulary v
    CROSS APPLY (SELECT LOWER(LTRIM(RTRIM(
        REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(
            v.Term, N'أ', N'ا'), N'إ', N'ا'), N'آ', N'ا'), N'ة', N'ه'), N'ى', N'ي'),
            NCHAR(1611), N''), NCHAR(1612), N''), NCHAR(1613), N''), NCHAR(1614), N''), NCHAR(1615), N''), NCHAR(1616), N''), NCHAR(1617), N''), NCHAR(1618), N'')
    ))) AS SymptomKey) n
),
Raw AS (
    SELECT c.TenantId, c.Id AS ConversationId, c.PatientId, c.SpecialtyId, c.CreatedAt, c.Language,
           t.Slug AS ClinicSlug, t.Name_En AS ClinicNameEn,
           CASE t.TimeZoneId WHEN 'Africa/Cairo' THEN 'Egypt Standard Time' ELSE 'UTC' END AS WinZone,
           j.[value] AS SymptomRaw
    FROM dbo.Conversations c
    JOIN dbo.Tenants t              ON t.Id = c.TenantId AND t.IsActive = 1
    JOIN dbo.ConversationReviews r  ON r.ConversationId = c.Id AND r.TenantId = c.TenantId
    CROSS APPLY OPENJSON(CASE WHEN ISJSON(r.Symptoms) = 1 THEN r.Symptoms ELSE N'[]' END) j
    WHERE j.[type] = 1                         -- strings only
      AND NULLIF(LTRIM(RTRIM(j.[value])), N'') IS NOT NULL
),
Normalised AS (
    SELECT r.*, n.SymptomKey,
           ROW_NUMBER() OVER (PARTITION BY r.ConversationId, n.SymptomKey ORDER BY (SELECT NULL)) AS rn
    FROM Raw r
    CROSS APPLY (SELECT LOWER(LTRIM(RTRIM(
        REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(
            r.SymptomRaw, N'أ', N'ا'), N'إ', N'ا'), N'آ', N'ا'), N'ة', N'ه'), N'ى', N'ي'),
            NCHAR(1611), N''), NCHAR(1612), N''), NCHAR(1613), N''), NCHAR(1614), N''), NCHAR(1615), N''), NCHAR(1616), N''), NCHAR(1617), N''), NCHAR(1618), N'')
    ))) AS SymptomKey) n
)
SELECT
    x.TenantId, x.ClinicSlug, x.ClinicNameEn,
    x.ConversationId,
    x.PatientId,
    x.SpecialtyId,
    s.[Key]                                 AS SpecialtyKey,
    s.Name_En                               AS SpecialtyNameEn,
    s.Name_Ar                               AS SpecialtyNameAr,
    x.Language,
    CAST(lt.StartedLocal AS date)           AS ConversationDate,
    DATEFROMPARTS(YEAR(lt.StartedLocal), MONTH(lt.StartedLocal), 1) AS ConversationMonth,
    CASE WHEN MONTH(lt.StartedLocal) IN (12, 1, 2) THEN 'Winter'
         WHEN MONTH(lt.StartedLocal) IN (3, 4, 5) THEN 'Spring'
         WHEN MONTH(lt.StartedLocal) IN (6, 7, 8) THEN 'Summer'
         ELSE 'Autumn' END                  AS Season,
    x.SymptomRaw,
    x.SymptomKey,
    ISNULL(v.GroupEn, x.SymptomKey)         AS SymptomGroupEn,
    ISNULL(v.GroupAr, x.SymptomKey)         AS SymptomGroupAr,
    CASE WHEN v.GroupEn IS NULL THEN 0 ELSE 1 END AS IsKnownSymptom
FROM Normalised x
CROSS APPLY (SELECT CAST(CAST(x.CreatedAt AS datetime2(0)) AT TIME ZONE 'UTC' AT TIME ZONE x.WinZone AS datetime2(0)) AS StartedLocal) lt
LEFT JOIN dbo.Specialties s  ON s.Id = x.SpecialtyId AND s.TenantId = x.TenantId
LEFT JOIN VocabularyKey v    ON v.SymptomKey = x.SymptomKey
WHERE x.rn = 1;
GO
