/*
  NABD Power BI: synthetic data for the reports (6 months, 1,000+ appointments and triage conversations).

  What it does
    - Creates a separate clinic, slug 'nabd-bi-demo', with its own branch, 5 AI specialties, 10 doctors and 300 patients.
      Nothing is added to the app's real clinic ('nabd'), so the demo app and its demo accounts stay as they are.
    - Every synthetic user is inactive (IsActive = 0) with an unusable password hash: nobody can sign in as them.
    - Running it again first deletes the previous 'nabd-bi-demo' clinic and everything in it, then builds it again.
      No other clinic is touched.
    - Deterministic: the same @Seed and the same day give the same data. Change @Seed for a different but similar set.

  All names, symptoms and payments are invented. There is no real patient data in this script.

  Run in SSMS or:  sqlcmd -S .\SQLEXPRESS -E -d Nabd -i 02_seed_bi_demo.sql
  Takes a few seconds.
*/
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;   -- required by the filtered unique indexes (sqlcmd defaults to OFF)
SET ANSI_NULLS ON;

DECLARE @Slug    varchar(64) = 'nabd-bi-demo';
DECLARE @Seed    int         = 2026;                          -- change for a different data set
DECLARE @Now     datetime2   = SYSUTCDATETIME();
DECLARE @Today   date        = CAST(SWITCHOFFSET(SYSDATETIMEOFFSET(), '+02:00') AS date);
DECLARE @First   date        = DATEADD(day, -182, @Today);    -- six months back
DECLARE @Zone    sysname     = 'Egypt Standard Time';

BEGIN TRANSACTION;

-------------------------------------------------------------------------------
-- 0. Remove the previous run of this clinic only
-------------------------------------------------------------------------------
DECLARE @Old uniqueidentifier = (SELECT Id FROM dbo.Tenants WHERE Slug = @Slug);
IF @Old IS NOT NULL
BEGIN
    UPDATE dbo.Conversations SET AppointmentId = NULL WHERE TenantId = @Old;
    UPDATE dbo.Appointments  SET ConversationId = NULL WHERE TenantId = @Old;
    DELETE FROM dbo.ConversationMessages WHERE TenantId = @Old;
    DELETE FROM dbo.ConversationReviews  WHERE TenantId = @Old;
    DELETE FROM dbo.Notifications        WHERE TenantId = @Old;
    DELETE FROM dbo.QueueTickets         WHERE TenantId = @Old;
    DELETE FROM dbo.Conversations        WHERE TenantId = @Old;
    DELETE FROM dbo.Payments             WHERE TenantId = @Old;
    DELETE FROM dbo.Appointments         WHERE TenantId = @Old;
    DELETE FROM dbo.DoctorSpecialties    WHERE TenantId = @Old;
    DELETE FROM dbo.DoctorSchedules      WHERE TenantId = @Old;
    DELETE FROM dbo.Doctors              WHERE TenantId = @Old;
    DELETE FROM dbo.Patients             WHERE TenantId = @Old;
    DELETE FROM dbo.RefreshTokens        WHERE UserId IN (SELECT Id FROM dbo.Users WHERE TenantId = @Old);
    DELETE FROM dbo.Users                WHERE TenantId = @Old;
    DELETE FROM dbo.Specialties          WHERE TenantId = @Old;
    DELETE FROM dbo.Branches             WHERE TenantId = @Old;
    DELETE FROM dbo.Tenants              WHERE Id = @Old;
END

-------------------------------------------------------------------------------
-- 1. Numbers table 0..9999 (no recursion needed) and a deterministic "random" helper:
--    CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, tag, n)), 1, 3) AS int) % 100 always gives the same 0..99 for the same inputs.
-------------------------------------------------------------------------------
DROP TABLE IF EXISTS #N;
WITH d AS (SELECT v FROM (VALUES (0),(1),(2),(3),(4),(5),(6),(7),(8),(9)) x(v))
SELECT a.v + b.v * 10 + c.v * 100 + e.v * 1000 AS n INTO #N FROM d a CROSS JOIN d b CROSS JOIN d c CROSS JOIN d e;
CREATE UNIQUE CLUSTERED INDEX IX ON #N(n);

-------------------------------------------------------------------------------
-- 2. Clinic, branch, specialties
-------------------------------------------------------------------------------
DECLARE @T uniqueidentifier = NEWID(), @Branch uniqueidentifier = NEWID();

INSERT dbo.Tenants (Id, Slug, ContactEmail, ContactPhone, TimeZoneId, PowerBiUrl, IsActive, Branding_Language, Branding_LogoUrl,
                    Branding_PrimaryColor, Branding_SecondaryColor, Branding_Theme, Name_Ar, Name_En, CreatedAt)
VALUES (@T, @Slug, N'bi-demo@nabd.test', N'0000000000', 'Africa/Cairo', NULL, 1, 'ar', NULL,
        '#0B8FAC', '#7BC1B7', 'light', N'نبض - بيانات التحليلات', N'NABD - Analytics demo', DATEADD(day, -200, @Now));

INSERT dbo.Branches (Id, Phone, IsActive, Address_Ar, Address_En, Name_Ar, Name_En, CreatedAt, TenantId)
VALUES (@Branch, N'0000000000', 1, N'عنوان تجريبي', N'Demo address', N'الفرع التجريبي', N'Demo branch', DATEADD(day, -200, @Now), @T);

DROP TABLE IF EXISTS #Spec;
CREATE TABLE #Spec (Ord int PRIMARY KEY, Id uniqueidentifier, [Key] varchar(50), NameEn nvarchar(100), NameAr nvarchar(100), Icon nvarchar(50),
                    Module varchar(30), DemandFrom int, DemandTo int,           -- share of bookings (0..99)
                    ConfirmPct int, EditPct int,                                -- review decisions; the rest is appointment_required
                    OutOfScopePct int, CancelPct int);
INSERT #Spec VALUES
 (1, NEWID(), 'internal_medicine', N'Internal Medicine', N'الباطنة',           N'Stethoscope', 'none',              0, 29, 62, 12,  4, 11),
 (2, NEWID(), 'dermatology',       N'Dermatology',       N'الجلدية',           N'Sparkles',    'none',             30, 51, 40, 34,  7, 15),
 (3, NEWID(), 'ent',               N'ENT',               N'الأنف والأذن والحنجرة', N'Ear',       'none',             52, 69, 58, 16,  6, 10),
 (4, NEWID(), 'orthopedics',       N'Orthopedics',       N'العظام',            N'Bone',        'none',             70, 87, 45, 27, 10, 12),
 (5, NEWID(), 'physical_therapy',  N'Physical Therapy',  N'العلاج الطبيعي',     N'Dumbbell',    'physical_therapy', 88, 99, 55, 20, 12,  9);

INSERT dbo.Specialties (Id, [Key], Icon, Module, IsActive, IsBookable, IsAiEnabled, QdrantCollectionName, RagConfigurationKey,
                        Description_Ar, Description_En, Name_Ar, Name_En, CreatedAt, TenantId)
SELECT Id, [Key], Icon, Module, 1, 1, 1, 'nabdbi_' + [Key], NULL, N'', N'', NameAr, NameEn, DATEADD(day, -200, @Now), @T FROM #Spec;

-------------------------------------------------------------------------------
-- 3. Doctors (2 per specialty). The first internal medicine doctor sees patients for free, as in the app's demo.
-------------------------------------------------------------------------------
DROP TABLE IF EXISTS #Doc;
CREATE TABLE #Doc (Ord int PRIMARY KEY, Id uniqueidentifier, UserId uniqueidentifier, SpecOrd int, NameEn nvarchar(100), NameAr nvarchar(100), Fee decimal(10,2));
INSERT #Doc VALUES
 ( 1, NEWID(), NEWID(), 1, N'Dr. Karim Fathy',   N'د. كريم فتحي',   0),
 ( 2, NEWID(), NEWID(), 1, N'Dr. Nour Hassan',   N'د. نور حسن',    350),
 ( 3, NEWID(), NEWID(), 2, N'Dr. Laila Mostafa', N'د. ليلى مصطفى', 450),
 ( 4, NEWID(), NEWID(), 2, N'Dr. Omar Zaki',     N'د. عمر زكي',    400),
 ( 5, NEWID(), NEWID(), 3, N'Dr. Heba Adel',     N'د. هبة عادل',   380),
 ( 6, NEWID(), NEWID(), 3, N'Dr. Tamer Saleh',   N'د. تامر صالح',  350),
 ( 7, NEWID(), NEWID(), 4, N'Dr. Yasser Nabil',  N'د. ياسر نبيل',  500),
 ( 8, NEWID(), NEWID(), 4, N'Dr. Rania Gamal',   N'د. رانيا جمال', 450),
 ( 9, NEWID(), NEWID(), 5, N'Dr. Salma Fouad',   N'د. سلمى فؤاد',  300),
 (10, NEWID(), NEWID(), 5, N'Dr. Mahmoud Ali',   N'د. محمود علي',  280);

INSERT dbo.Users (Id, Email, PasswordHash, Role, IsEmailConfirmed, IsActive, FailedLogins, LockedUntil, LastLoginAt, SecurityStamp,
                  DisplayName_Ar, DisplayName_En, CreatedAt, TenantId)
SELECT UserId, CONCAT('doctor', Ord, '@bi-demo.nabd.test'), N'!synthetic-account-no-sign-in', 'doctor', 1, 0, 0, NULL, NULL, NEWID(),
       NameAr, NameEn, DATEADD(day, -200, @Now), @T FROM #Doc;

INSERT dbo.Doctors (Id, UserId, YearsOfExperience, IsActive, Bio_Ar, Bio_En, ConsultationFee_Amount, ConsultationFee_Currency,
                    Name_Ar, Name_En, Title_Ar, Title_En, CreatedAt, TenantId)
SELECT d.Id, d.UserId, 5 + d.Ord, 1, N'', N'', d.Fee, 'EGP', d.NameAr, d.NameEn, s.NameAr, s.NameEn, DATEADD(day, -200, @Now), @T
FROM #Doc d JOIN #Spec s ON s.Ord = d.SpecOrd;

INSERT dbo.DoctorSpecialties (Id, DoctorId, SpecialtyId, CreatedAt, TenantId)
SELECT NEWID(), d.Id, s.Id, DATEADD(day, -200, @Now), @T FROM #Doc d JOIN #Spec s ON s.Ord = d.SpecOrd;

-------------------------------------------------------------------------------
-- 4. Patients (300). Patients 0..11 are the "repeat no-show" group: they book often and miss a third of visits.
-------------------------------------------------------------------------------
DROP TABLE IF EXISTS #Pat;
CREATE TABLE #Pat (Ord int PRIMARY KEY, Id uniqueidentifier, UserId uniqueidentifier, NameEn nvarchar(100), NameAr nvarchar(100), Gender varchar(10));
WITH FirstF AS (SELECT * FROM (VALUES (0,N'Mona',N'منى'),(1,N'Sara',N'سارة'),(2,N'Aya',N'آية'),(3,N'Hana',N'هنا'),(4,N'Dina',N'دينا'),(5,N'Rana',N'رنا'),(6,N'Yara',N'يارا'),(7,N'Nada',N'ندى'),(8,N'Mariam',N'مريم'),(9,N'Farida',N'فريدة')) x(i,en,ar)),
     FirstM AS (SELECT * FROM (VALUES (0,N'Ahmed',N'أحمد'),(1,N'Mohamed',N'محمد'),(2,N'Youssef',N'يوسف'),(3,N'Omar',N'عمر'),(4,N'Ali',N'علي'),(5,N'Khaled',N'خالد'),(6,N'Mostafa',N'مصطفى'),(7,N'Hassan',N'حسن'),(8,N'Tarek',N'طارق'),(9,N'Ziad',N'زياد')) x(i,en,ar)),
     Last   AS (SELECT * FROM (VALUES (0,N'Samir',N'سمير'),(1,N'Adel',N'عادل'),(2,N'Fawzy',N'فوزي'),(3,N'Ragab',N'رجب'),(4,N'Shawky',N'شوقي'),(5,N'Hamdy',N'حمدي'),(6,N'Lotfy',N'لطفي'),(7,N'Saad',N'سعد'),(8,N'Magdy',N'مجدي'),(9,N'Fathy',N'فتحي'),(10,N'Kamal',N'كمال'),(11,N'Osman',N'عثمان'),(12,N'Badr',N'بدر'),(13,N'Helmy',N'حلمي'),(14,N'Ezz',N'عز')) x(i,en,ar))
INSERT #Pat (Ord, Id, UserId, NameEn, NameAr, Gender)
SELECT n.n, NEWID(), NEWID(),
       CONCAT(CASE WHEN n.n % 2 = 0 THEN ff.en ELSE fm.en END, N' ', l.en),
       CONCAT(CASE WHEN n.n % 2 = 0 THEN ff.ar ELSE fm.ar END, N' ', l.ar),
       CASE WHEN n.n % 2 = 0 THEN 'female' ELSE 'male' END
FROM #N n
JOIN FirstF ff ON ff.i = (n.n / 2) % 10
JOIN FirstM fm ON fm.i = (n.n / 2) % 10
JOIN Last   l  ON l.i  = (n.n / 20) % 15
WHERE n.n < 300;

INSERT dbo.Users (Id, Email, PasswordHash, Role, IsEmailConfirmed, IsActive, FailedLogins, LockedUntil, LastLoginAt, SecurityStamp,
                  DisplayName_Ar, DisplayName_En, CreatedAt, TenantId)
SELECT UserId, CONCAT('patient', Ord, '@bi-demo.nabd.test'), N'!synthetic-account-no-sign-in', 'patient', 1, 0, 0, NULL, NULL, NEWID(),
       NameAr, NameEn, DATEADD(day, -200, @Now), @T FROM #Pat;

INSERT dbo.Patients (Id, UserId, DateOfBirth, Gender, Phone, Area, BloodType, Insurance_ProviderEn, Insurance_ProviderAr, Insurance_PolicyNumber,
                     Insurance_CoveragePercent, Insurance_ValidUntil, Name_Ar, Name_En, CreatedAt, TenantId)
SELECT Id, UserId, DATEADD(day, -(6570 + CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'dob', Ord)), 1, 3) AS int) % 18250), @Today), Gender, NULL, NULL, NULL, NULL, NULL, NULL,
       NULL, NULL, NameAr, NameEn, DATEADD(day, -200, @Now), @T FROM #Pat;

-------------------------------------------------------------------------------
-- 5. Pools that shape the patterns: busier Saturdays and Sundays, slowly growing demand, closed on Fridays,
--    morning (10-12) and evening (18-20) peaks.
-------------------------------------------------------------------------------
DROP TABLE IF EXISTS #DayPool, #HourPool;
WITH Days AS (
    SELECT DATEADD(day, n.n, @First) AS D, n.n AS I FROM #N n WHERE n.n < 182
), Weighted AS (
    SELECT D, CASE (DATEDIFF(day, '19000106', D) % 7)          -- 0 = Saturday
                   WHEN 0 THEN 5 WHEN 1 THEN 6 WHEN 2 THEN 4 WHEN 3 THEN 4 WHEN 4 THEN 3 WHEN 5 THEN 4 ELSE 0 END
              + I / 60 AS W                                     -- +0..3 as the months pass
    FROM Days
)
SELECT ROW_NUMBER() OVER (ORDER BY D, n.n) - 1 AS Slot, D INTO #DayPool
FROM Weighted JOIN #N n ON n.n < W
WHERE (DATEDIFF(day, '19000106', D) % 7) <> 6;                  -- Friday closed
DECLARE @DaySlots int = (SELECT COUNT(*) FROM #DayPool);

SELECT ROW_NUMBER() OVER (ORDER BY h.H, n.n) - 1 AS Slot, h.H INTO #HourPool
FROM (VALUES (9,2),(10,4),(11,5),(12,4),(13,2),(14,1),(15,1),(16,2),(17,3),(18,5),(19,5),(20,3)) h(H, W)
JOIN #N n ON n.n < h.W;
DECLARE @HourSlots int = (SELECT COUNT(*) FROM #HourPool);

-------------------------------------------------------------------------------
-- 6. Past appointments (1,250) over the last six months
-------------------------------------------------------------------------------
DROP TABLE IF EXISTS #Appt;
CREATE TABLE #Appt (N int PRIMARY KEY, Id uniqueidentifier, PatientOrd int, DocOrd int, SpecOrd int, StartsAt datetime2, CreatedAt datetime2,
                    Status varchar(20), CancelledAt datetime2 NULL, Reason nvarchar(200) NULL, Fee decimal(10,2), ConfirmedAt datetime2 NULL);

WITH Pick AS (
    SELECT n.n AS N,
           CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'spec', n.n)), 1, 3) AS int) % 100              AS RSpec,
           CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'doc', n.n)), 1, 3) AS int) % 2                 AS RDoc,
           CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'day', n.n)), 1, 3) AS int) % @DaySlots         AS RDay,
           CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'hour', n.n)), 1, 3) AS int) % @HourSlots       AS RHour,
           CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'half', n.n)), 1, 3) AS int) % 2                AS RHalf,
           CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'pat', n.n)), 1, 3) AS int) % 100               AS RCohort,
           CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'patid', n.n)), 1, 3) AS int) % 288             AS RPat,
           CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'status', n.n)), 1, 3) AS int) % 100            AS RStatus,
           CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'lead', n.n)), 1, 3) AS int) % 504              AS RLeadHours,
           CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'reason', n.n)), 1, 3) AS int) % 9              AS RReason
    FROM #N n WHERE n.n < 1250
), Shaped AS (
    SELECT p.*, s.Ord AS SpecOrd, s.CancelPct,
           (SELECT d.Ord FROM #Doc d WHERE d.SpecOrd = s.Ord ORDER BY d.Ord OFFSET p.RDoc ROWS FETCH NEXT 1 ROWS ONLY) AS DocOrd,
           CASE WHEN p.RCohort < 8 THEN p.RPat % 12 ELSE 12 + p.RPat END AS PatientOrd,
           CAST(DATEADD(minute, hp.H * 60 + p.RHalf * 30, CAST(dp.D AS datetime2)) AT TIME ZONE @Zone AT TIME ZONE 'UTC' AS datetime2) AS StartsAt
    FROM Pick p
    JOIN #Spec s     ON p.RSpec BETWEEN s.DemandFrom AND s.DemandTo
    JOIN #DayPool dp ON dp.Slot = p.RDay
    JOIN #HourPool hp ON hp.Slot = p.RHour
)
INSERT #Appt (N, Id, PatientOrd, DocOrd, SpecOrd, StartsAt, CreatedAt, Status, CancelledAt, Reason, Fee, ConfirmedAt)
SELECT x.N, NEWID(), x.PatientOrd, x.DocOrd, x.SpecOrd, x.StartsAt,
       DATEADD(hour, -(2 + x.RLeadHours), x.StartsAt) AS CreatedAt,
       CASE WHEN x.StartsAt > @Now THEN 'confirmed'
            WHEN x.RStatus < x.CancelPct THEN 'cancelled'
            WHEN x.PatientOrd < 12 AND x.RStatus >= 65 THEN 'no_show'            -- repeat no-show group: about 1 in 3 visits
            WHEN x.PatientOrd >= 12 AND x.RStatus >= 93 THEN 'no_show'           -- everyone else: about 7%
            ELSE 'completed' END,
       NULL, NULL, d.Fee, NULL
FROM Shaped x JOIN #Doc d ON d.Ord = x.DocOrd;

-- Times that follow from the status. Reasons are typed by patients, so some are messy on purpose (spaces, case, Arabic, blank):
-- the view cleans them.
UPDATE a SET
    ConfirmedAt = DATEADD(minute, 4, a.CreatedAt),
    CancelledAt = CASE WHEN a.Status = 'cancelled'
                       THEN DATEADD(hour, (DATEDIFF(hour, a.CreatedAt, a.StartsAt) * (20 + CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'cx', a.N)), 1, 3) AS int) % 70)) / 100, a.CreatedAt) END,
    Reason = CASE WHEN a.Status <> 'cancelled' THEN NULL ELSE CHOOSE(1 + CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'reason', a.N)), 1, 3) AS int) % 9,
                 N'Schedule conflict', N'  schedule conflict ', N'عندي ظرف في الميعاد', N'Feeling better now', N'اتحسنت الحمد لله',
                 N'Travelling', N'Price is too high', N'Going to another doctor', N'') END
FROM #Appt a;

-- 40 holds that expired before payment (never bookings; they feed the failed and pending payment numbers)
INSERT #Appt (N, Id, PatientOrd, DocOrd, SpecOrd, StartsAt, CreatedAt, Status, CancelledAt, Reason, Fee, ConfirmedAt)
SELECT 5000 + a.N, NEWID(), (a.PatientOrd + 17) % 300, d2.Ord, d2.SpecOrd, DATEADD(minute, 30, a.StartsAt), DATEADD(minute, -90, a.StartsAt),
       'expired', NULL, NULL, d2.Fee, NULL
FROM #Appt a
JOIN #Doc d2 ON d2.Ord = ((a.DocOrd % 9) + 2)          -- never the free doctor
WHERE a.N % 31 = 0 AND a.StartsAt < @Now;

-- 60 upcoming confirmed visits in the next two weeks. Each doctor and each patient gets distinct times,
-- because the database allows only one live booking per doctor and time, and per patient and time.
INSERT #Appt (N, Id, PatientOrd, DocOrd, SpecOrd, StartsAt, CreatedAt, Status, CancelledAt, Reason, Fee, ConfirmedAt)
SELECT 8000 + n.n, NEWID(), (n.n * 7) % 300, d.Ord, d.SpecOrd, f.StartsAt, DATEADD(day, -2, @Now), 'confirmed', NULL, NULL, d.Fee, DATEADD(day, -2, @Now)
FROM #N n
JOIN #Doc d ON d.Ord = (n.n % 10) + 1
CROSS APPLY (SELECT DATEADD(day, 1 + (n.n / 10) * 2, @Today) AS D0) d0
CROSS APPLY (SELECT CASE WHEN DATEDIFF(day, '19000106', d0.D0) % 7 = 6 THEN DATEADD(day, 1, d0.D0) ELSE d0.D0 END AS D1) d1
CROSS APPLY (SELECT CAST(DATEADD(hour, 10 + n.n % 3, CAST(d1.D1 AS datetime2)) AT TIME ZONE @Zone AT TIME ZONE 'UTC' AS datetime2) AS StartsAt) f
WHERE n.n < 60;

INSERT dbo.Appointments (Id, PatientId, DoctorId, SpecialtyId, BranchId, ConversationId, StartsAt, EndsAt, Status, HoldExpiresAt, ConfirmedAt,
                         CancelledAt, CancellationReason, Fee_Amount, Fee_Currency, CreatedAt, TenantId)
SELECT a.Id, p.Id, d.Id, s.Id, @Branch, NULL, a.StartsAt, DATEADD(minute, 30, a.StartsAt), a.Status,
       CASE WHEN a.Status = 'expired' THEN DATEADD(minute, 10, a.CreatedAt) END,
       a.ConfirmedAt, a.CancelledAt, a.Reason, a.Fee, 'EGP', a.CreatedAt, @T
FROM #Appt a
JOIN #Pat p  ON p.Ord = a.PatientOrd
JOIN #Doc d  ON d.Ord = a.DocOrd
JOIN #Spec s ON s.Ord = a.SpecOrd;

-------------------------------------------------------------------------------
-- 7. Paymob payments
--    Paid visits: about 8% needed a second attempt after a declined card.
--    Cancelled paid visits: about 70% refunded (cancelled in time), the rest kept the fee.
--    Expired holds: the payment failed or was left pending.
-------------------------------------------------------------------------------
DROP TABLE IF EXISTS #Pay;
SELECT a.Id AS AppointmentId, a.PatientOrd, a.Fee, a.Status, a.CreatedAt, a.CancelledAt, a.N,
       CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'retry', a.N)), 1, 3) AS int) % 100 AS RRetry,
       CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'refund', a.N)), 1, 3) AS int) % 100 AS RRefund,
       CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'method', a.N)), 1, 3) AS int) % 100 AS RMethod
INTO #Pay FROM #Appt a WHERE a.Fee > 0;

-- declined first attempts
INSERT dbo.Payments (Id, AppointmentId, PatientId, Method, Status, MerchantReference, ProviderIntentionId, ProviderOrderId, ProviderTransactionId,
                     FailureReason, PaidAt, RefundedAt, NeedsRefund, Amount_Amount, Amount_Currency, CreatedAt, TenantId)
SELECT x.Id, y.AppointmentId, p.Id, 'card', 'failed', CONCAT('NABDBI-', x.Id), NULL, NULL, NULL,
       CASE WHEN y.RRetry % 2 = 0 THEN N'Card declined' ELSE N'Insufficient funds' END, NULL, NULL, 0, y.Fee, 'EGP', DATEADD(minute, 1, y.CreatedAt), @T
FROM #Pay y JOIN #Pat p ON p.Ord = y.PatientOrd CROSS APPLY (SELECT NEWID() AS Id) x
WHERE (y.Status <> 'expired' AND y.RRetry < 8) OR (y.Status = 'expired' AND y.RRetry < 70);

-- successful, refunded and pending attempts
INSERT dbo.Payments (Id, AppointmentId, PatientId, Method, Status, MerchantReference, ProviderIntentionId, ProviderOrderId, ProviderTransactionId,
                     FailureReason, PaidAt, RefundedAt, NeedsRefund, Amount_Amount, Amount_Currency, CreatedAt, TenantId)
SELECT x.Id, y.AppointmentId, p.Id,
       CASE WHEN y.RMethod < 60 THEN 'card' WHEN y.RMethod < 90 THEN 'wallet' ELSE 'kiosk' END,
       CASE WHEN y.Status = 'expired' THEN 'pending'
            WHEN y.Status = 'cancelled' AND y.RRefund < 70 THEN 'refunded'
            ELSE 'paid' END,
       CONCAT('NABDBI-', x.Id), NULL, NULL, NULL, NULL,
       CASE WHEN y.Status = 'expired' THEN NULL ELSE DATEADD(minute, 3, y.CreatedAt) END,
       CASE WHEN y.Status = 'cancelled' AND y.RRefund < 70 THEN DATEADD(hour, 6 + y.RRefund, y.CancelledAt) END,
       0, y.Fee, 'EGP', DATEADD(minute, 2, y.CreatedAt), @T
FROM #Pay y JOIN #Pat p ON p.Ord = y.PatientOrd CROSS APPLY (SELECT NEWID() AS Id) x
WHERE y.Status <> 'expired' OR y.RRetry >= 70;

-------------------------------------------------------------------------------
-- 8. Triage conversations
--    A) About 1 in 6 past visits started as an AI chat that the doctor turned into "book an appointment" (linked both ways).
--    B) 950 other chats. Decisions follow each specialty's confirm / edit rates, so dermatology and orthopedics stand out
--       for edits. Chats from the last two days are still open or waiting for a doctor.
--    Seasonal symptoms: ENT complaints rise from November, skin and sunburn complaints peak in summer.
-------------------------------------------------------------------------------
DROP TABLE IF EXISTS #Conv;
CREATE TABLE #Conv (K int PRIMARY KEY, Id uniqueidentifier, PatientOrd int, SpecOrd int, StartedAt datetime2, Status varchar(30), Decision varchar(40) NULL,
                    Urgency varchar(20), Emergency bit, Lang varchar(2), AppointmentId uniqueidentifier NULL, RScope int, RKnow int, RSum int, RTurn int, RevDocOrd int NULL);

-- A) chats that led to a booking
INSERT #Conv (K, Id, PatientOrd, SpecOrd, StartedAt, Status, Decision, Urgency, Emergency, Lang, AppointmentId, RScope, RKnow, RSum, RTurn, RevDocOrd)
SELECT a.N, NEWID(), a.PatientOrd, a.SpecOrd, DATEADD(hour, -(20 + a.N % 50), a.CreatedAt), 'appointment_confirmed', 'request_patient_appointment',
       CASE WHEN a.N % 9 = 0 THEN 'urgent' ELSE 'routine' END, 0, CASE WHEN a.N % 5 = 0 THEN 'en' ELSE 'ar' END, a.Id,
       CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'scope', a.N)), 1, 3) AS int) % 100, CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'know', a.N)), 1, 3) AS int) % 100,
       CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'sum', a.N)), 1, 3) AS int) % 100, CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'turn', a.N)), 1, 3) AS int) % 100, a.DocOrd
FROM #Appt a
WHERE a.N < 1250 AND a.N % 6 = 0 AND a.Status IN ('completed', 'no_show', 'cancelled');

-- B) other chats
WITH Pick AS (
    SELECT n.n + 20000 AS K,
           CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'cday', n.n)), 1, 3) AS int) % @DaySlots AS RDay,
           CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'chour', n.n)), 1, 3) AS int) % @HourSlots AS RHour,
           CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'cspec', n.n)), 1, 3) AS int) % 100 AS RSpec,
           CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'cpat', n.n)), 1, 3) AS int) % 300 AS RPat,
           CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'cdec', n.n)), 1, 3) AS int) % 100 AS RDec,
           CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'curg', n.n)), 1, 3) AS int) % 100 AS RUrg,
           CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'clang', n.n)), 1, 3) AS int) % 100 AS RLang,
           CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'cscope', n.n)), 1, 3) AS int) % 100 AS RScope,
           CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'cknow', n.n)), 1, 3) AS int) % 100 AS RKnow,
           CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'csum', n.n)), 1, 3) AS int) % 100 AS RSum,
           CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'cturn', n.n)), 1, 3) AS int) % 100 AS RTurn,
           CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'crev', n.n)), 1, 3) AS int) % 2 AS RRev
    FROM #N n WHERE n.n < 950
), Placed AS (
    SELECT p.*, dp.D,
           -- seasonal shift: in winter months part of the chats move to ENT, in summer to dermatology
           CASE WHEN MONTH(dp.D) IN (11, 12, 1, 2) AND p.RSpec % 4 = 0 THEN 3
                WHEN MONTH(dp.D) IN (6, 7, 8) AND p.RSpec % 4 = 0 THEN 2
                ELSE (SELECT s.Ord FROM #Spec s WHERE p.RSpec BETWEEN s.DemandFrom AND s.DemandTo) END AS SpecOrd,
           CAST(DATEADD(minute, hp.H * 60 + p.RHour % 60, CAST(dp.D AS datetime2)) AT TIME ZONE @Zone AT TIME ZONE 'UTC' AS datetime2) AS StartedAt
    FROM Pick p JOIN #DayPool dp ON dp.Slot = p.RDay JOIN #HourPool hp ON hp.Slot = p.RHour
)
INSERT #Conv (K, Id, PatientOrd, SpecOrd, StartedAt, Status, Decision, Urgency, Emergency, Lang, AppointmentId, RScope, RKnow, RSum, RTurn, RevDocOrd)
SELECT x.K, NEWID(), x.RPat, x.SpecOrd, x.StartedAt,
       CASE WHEN x.StartedAt > DATEADD(hour, -6, @Now) THEN 'in_progress'
            WHEN x.StartedAt > DATEADD(day, -2, @Now) THEN 'pending_doctor_review'
            WHEN x.RDec < s.ConfirmPct THEN 'confirmed'
            WHEN x.RDec < s.ConfirmPct + s.EditPct THEN 'edited'
            ELSE 'appointment_required' END,
       CASE WHEN x.StartedAt > DATEADD(day, -2, @Now) THEN NULL
            WHEN x.RDec < s.ConfirmPct THEN 'confirm_ai_response'
            WHEN x.RDec < s.ConfirmPct + s.EditPct THEN 'edit_ai_response'
            ELSE 'request_patient_appointment' END,
       CASE WHEN x.RUrg < 3 THEN 'emergency' WHEN x.RUrg < 20 THEN 'urgent' ELSE 'routine' END,
       CASE WHEN x.RUrg < 3 THEN 1 ELSE 0 END,
       CASE WHEN x.RLang < 80 THEN 'ar' ELSE 'en' END, NULL, x.RScope, x.RKnow, x.RSum, x.RTurn,
       (SELECT d.Ord FROM #Doc d WHERE d.SpecOrd = x.SpecOrd ORDER BY d.Ord OFFSET x.RRev ROWS FETCH NEXT 1 ROWS ONLY)
FROM Placed x JOIN #Spec s ON s.Ord = x.SpecOrd
WHERE x.StartedAt < @Now;

-- Symptom vocabulary by specialty and language. Month weights make winter and summer complaints visible.
DROP TABLE IF EXISTS #Sym;
CREATE TABLE #Sym (SpecOrd int, I int, Ar nvarchar(100), En nvarchar(100), Season varchar(10) NULL);
INSERT #Sym VALUES
 (1,0,N'صداع',N'Headache',NULL),(1,1,N'دوخة',N'Dizziness',NULL),(1,2,N'إرهاق',N'Fatigue',NULL),(1,3,N'عطش شديد',N'Excessive thirst','summer'),
 (1,4,N'كثرة التبول',N'Frequent urination',NULL),(1,5,N'خفقان',N'Palpitations',NULL),(1,6,N'ارتفاع الضغط',N'High blood pressure',NULL),(1,7,N'حرارة',N'Fever','winter'),
 (2,0,N'حكة',N'Itching',NULL),(2,1,N'طفح جلدي',N'Rash','summer'),(2,2,N'حب الشباب',N'Acne',NULL),(2,3,N'تساقط الشعر',N'Hair loss',NULL),
 (2,4,N'جفاف الجلد',N'Dry skin','winter'),(2,5,N'حروق الشمس',N'Sunburn','summer'),
 (3,0,N'التهاب الحلق',N'Sore throat','winter'),(3,1,N'احتقان الأنف',N'Nasal congestion','winter'),(3,2,N'ألم الأذن',N'Ear pain',NULL),
 (3,3,N'طنين',N'Tinnitus',NULL),(3,4,N'سعال',N'Cough','winter'),(3,5,N'حرارة',N'Fever','winter'),
 (4,0,N'ألم الركبة',N'Knee pain',NULL),(4,1,N'ألم أسفل الظهر',N'Lower back pain',NULL),(4,2,N'تيبس الرقبة',N'Neck stiffness',NULL),
 (4,3,N'ألم الكتف',N'Shoulder pain',NULL),(4,4,N'تورم المفصل',N'Joint swelling',NULL),
 (5,0,N'ألم أسفل الظهر',N'Lower back pain',NULL),(5,1,N'ضعف العضلات',N'Muscle weakness',NULL),(5,2,N'محدودية الحركة',N'Limited movement',NULL),
 (5,3,N'ألم الكتف',N'Shoulder pain',NULL),(5,4,N'ألم الركبة',N'Knee pain',NULL);

INSERT dbo.Conversations (Id, PatientId, SpecialtyId, SpecialtyKey, QdrantCollectionName, RagConfigurationKey, Language, Status, Urgency, MessageCount,
                          LastActivityAt, EndedAt, EndReason, EmergencyRaisedAt, EmergencyEscalatedAt, EmergencyAcknowledgedAt, EmergencyAcknowledgedByUserId,
                          AppointmentId, SpecialtyName_Ar, SpecialtyName_En, CreatedAt, TenantId)
SELECT c.Id, p.Id, s.Id, s.[Key], 'nabdbi_' + s.[Key], NULL, c.Lang, c.Status, c.Urgency,
       CASE WHEN c.Emergency = 1 THEN 2 ELSE 4 END,
       DATEADD(minute, 6, c.StartedAt),
       CASE WHEN c.Status = 'in_progress' THEN NULL ELSE DATEADD(minute, 7, c.StartedAt) END,
       CASE WHEN c.Status = 'in_progress' THEN NULL WHEN c.Emergency = 1 THEN 'emergency' ELSE 'patient' END,
       CASE WHEN c.Emergency = 1 THEN DATEADD(minute, 1, c.StartedAt) END,
       CASE WHEN c.Emergency = 1 AND c.RTurn >= 85 THEN DATEADD(minute, 6, c.StartedAt) END,
       CASE WHEN c.Emergency = 1 AND c.Status <> 'in_progress' THEN DATEADD(minute, 2 + c.RTurn % 14, c.StartedAt) END,
       CASE WHEN c.Emergency = 1 AND c.Status <> 'in_progress' THEN rd.UserId END,
       c.AppointmentId, s.NameAr, s.NameEn, c.StartedAt, @T
FROM #Conv c JOIN #Pat p ON p.Ord = c.PatientOrd JOIN #Spec s ON s.Ord = c.SpecOrd LEFT JOIN #Doc rd ON rd.Ord = c.RevDocOrd;

UPDATE a SET ConversationId = c.Id
FROM dbo.Appointments a JOIN #Conv c ON c.AppointmentId = a.Id
WHERE a.TenantId = @T;

-- Review items: AI summary with 2-3 symptoms (in the chat's language), the doctor's decision and when it was made.
INSERT dbo.ConversationReviews (Id, ConversationId, AssignedDoctorId, Overview, PreliminaryAssessment, Symptoms, MedicalHistory, Answers, Measurements,
                                Recommendations, WarningSigns, OriginalAiResponse, EditedResponse, Decision, DecisionReason, ReviewedByDoctorId, ReviewedAt,
                                CreatedAt, TenantId, SummaryAttempts, SummaryRequestedAt)
SELECT NEWID(), c.Id, NULL,
       CASE WHEN c.RSum < 4 THEN NULL ELSE N'[synthetic] AI summary for analytics testing.' END,
       CASE WHEN c.RSum < 4 THEN NULL ELSE N'[synthetic] Preliminary assessment.' END,
       sy.Json, N'[]', N'[]', N'[]', N'[]',
       CASE WHEN c.Emergency = 1 THEN CASE WHEN c.Lang = 'ar' THEN N'["ألم في الصدر"]' ELSE N'["Chest pain"]' END ELSE N'[]' END,
       CASE WHEN c.RSum < 4 THEN NULL ELSE N'[synthetic] AI response draft.' END,
       CASE WHEN c.Decision = 'edit_ai_response' THEN N'[synthetic] Doctor-edited response.' END,
       c.Decision,
       CASE WHEN c.Decision = 'request_patient_appointment' THEN N'[synthetic] Needs an examination.' END,
       CASE WHEN c.Decision IS NOT NULL THEN d.Id END,
       CASE WHEN c.Decision IS NOT NULL THEN DATEADD(minute, 7 + CASE c.Urgency WHEN 'emergency' THEN 3 + c.RTurn % 20
                                                                               WHEN 'urgent' THEN 10 + c.RTurn % 50
                                                                               ELSE 25 + (c.RTurn * c.RTurn) / 12 END, c.StartedAt) END,
       DATEADD(minute, 7, c.StartedAt), @T, 1, DATEADD(minute, 7, c.StartedAt)
FROM #Conv c
LEFT JOIN #Doc d ON d.Ord = c.RevDocOrd
CROSS APPLY (
    SELECT N'[' + STRING_AGG(N'"' + q.Term + N'"', N',') + N']' AS Json
    FROM (
        SELECT TOP (2 + c.K % 2) CASE WHEN c.Lang = 'ar' THEN y.Ar ELSE y.En END AS Term
        FROM #Sym y
        WHERE y.SpecOrd = c.SpecOrd
        ORDER BY CASE WHEN y.Season = 'winter' AND MONTH(c.StartedAt) IN (11, 12, 1, 2) THEN 0
                      WHEN y.Season = 'summer' AND MONTH(c.StartedAt) IN (6, 7, 8) THEN 0
                      ELSE 1 END,
                 CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(@Seed, 'sym', c.K, y.I)), 1, 3) AS int)
    ) q
) sy
WHERE c.Status <> 'in_progress';

-- Messages: patient, AI, patient, AI. The first AI reply is sometimes out_of_scope (wrong specialty chosen) or no_knowledge.
-- Emergencies get the system's emergency advice and stop.
INSERT dbo.ConversationMessages (Id, ConversationId, Sequence, Role, Kind, Content, MedicalFileId, ClientMessageId, SentAt, CreatedAt, TenantId, Sources, InReplyToId)
SELECT NEWID(), c.Id, m.Seq, m.Role, m.Kind, m.Content, NULL, NULL, DATEADD(minute, m.Seq, c.StartedAt), DATEADD(minute, m.Seq, c.StartedAt), @T, NULL, NULL
FROM #Conv c
JOIN #Spec s ON s.Ord = c.SpecOrd
CROSS APPLY (VALUES
    (1, 'patient', 'text', N'[synthetic] patient message'),
    (2, CASE WHEN c.Emergency = 1 THEN 'system' ELSE 'assistant' END,
        CASE WHEN c.Emergency = 1 THEN 'emergency_guidance'
             WHEN c.RScope < s.OutOfScopePct THEN 'out_of_scope'
             WHEN c.RKnow < 5 THEN 'no_knowledge'
             ELSE 'question' END, N'[synthetic] reply'),
    (3, 'patient', 'text', N'[synthetic] patient message'),
    (4, 'assistant', 'assessment', N'[synthetic] assessment')
) m(Seq, Role, Kind, Content)
WHERE c.Emergency = 0 OR m.Seq <= 2;

COMMIT TRANSACTION;

-- Summary of what was created
SELECT 'appointments' AS Item, COUNT(*) AS Rows FROM dbo.Appointments WHERE TenantId = @T
UNION ALL SELECT 'payments', COUNT(*) FROM dbo.Payments WHERE TenantId = @T
UNION ALL SELECT 'conversations', COUNT(*) FROM dbo.Conversations WHERE TenantId = @T
UNION ALL SELECT 'reviews', COUNT(*) FROM dbo.ConversationReviews WHERE TenantId = @T
UNION ALL SELECT 'messages', COUNT(*) FROM dbo.ConversationMessages WHERE TenantId = @T
UNION ALL SELECT 'patients', COUNT(*) FROM dbo.Patients WHERE TenantId = @T
UNION ALL SELECT 'doctors', COUNT(*) FROM dbo.Doctors WHERE TenantId = @T;
