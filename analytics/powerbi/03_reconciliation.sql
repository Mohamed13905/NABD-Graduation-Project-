/*
  NABD Power BI: data quality and reconciliation. Run after 01_views.sql (and 02_seed_bi_demo.sql for the demo data),
  before opening Power BI. Every check returns its numbers and PASS or FAIL. Anything FAIL: fix before building visuals.

  Set @Slug to the clinic you are reporting on: 'nabd-bi-demo' for the synthetic data, 'nabd' for the app's real clinic.
*/
SET NOCOUNT ON;
DECLARE @Slug varchar(64) = 'nabd-bi-demo';
DECLARE @T uniqueidentifier = (SELECT Id FROM dbo.Tenants WHERE Slug = @Slug);

IF @T IS NULL BEGIN RAISERROR('No clinic with that slug.', 16, 1); RETURN; END;

WITH
Ops   AS (SELECT * FROM dbo.vw_Nabd_Operations_Revenue WHERE TenantId = @T),
Ai    AS (SELECT * FROM dbo.vw_Nabd_AI_Triage_Performance WHERE TenantId = @T),
Sym   AS (SELECT * FROM dbo.vw_Nabd_Common_Symptoms WHERE TenantId = @T),
Src AS (
    SELECT
        (SELECT COUNT(*) FROM dbo.Appointments WHERE TenantId = @T)                                        AS SrcAppointments,
        (SELECT COUNT(*) FROM dbo.Conversations WHERE TenantId = @T)                                       AS SrcConversations,
        (SELECT ISNULL(SUM(Amount_Amount), 0) FROM dbo.Payments WHERE TenantId = @T AND Status IN ('paid', 'refunded')) AS SrcCaptured,
        (SELECT ISNULL(SUM(Amount_Amount), 0) FROM dbo.Payments WHERE TenantId = @T AND Status = 'refunded') AS SrcRefunded,
        (SELECT COUNT(*) FROM dbo.Payments WHERE TenantId = @T)                                            AS SrcPayments
)
SELECT Check_, Expected, Actual, CASE WHEN Ok = 1 THEN 'PASS' ELSE 'FAIL' END AS Result
FROM (
    SELECT 1 AS Ord, 'Operations view has one row per appointment' AS Check_,
           CAST(s.SrcAppointments AS varchar(20)) AS Expected, CAST((SELECT COUNT(*) FROM Ops) AS varchar(20)) AS Actual,
           CASE WHEN s.SrcAppointments = (SELECT COUNT(*) FROM Ops) THEN 1 ELSE 0 END AS Ok FROM Src s
    UNION ALL
    SELECT 2, 'No duplicate AppointmentId in the operations view', '0',
           CAST((SELECT COUNT(*) - COUNT(DISTINCT AppointmentId) FROM Ops) AS varchar(20)),
           CASE WHEN (SELECT COUNT(*) - COUNT(DISTINCT AppointmentId) FROM Ops) = 0 THEN 1 ELSE 0 END
    UNION ALL
    SELECT 3, 'Gross revenue matches captured Paymob payments', CAST(s.SrcCaptured AS varchar(20)),
           CAST((SELECT SUM(GrossRevenue) FROM Ops) AS varchar(20)),
           CASE WHEN s.SrcCaptured = (SELECT SUM(GrossRevenue) FROM Ops) THEN 1 ELSE 0 END FROM Src s
    UNION ALL
    SELECT 4, 'Refunds match refunded Paymob payments', CAST(s.SrcRefunded AS varchar(20)),
           CAST((SELECT SUM(RefundedAmount) FROM Ops) AS varchar(20)),
           CASE WHEN s.SrcRefunded = (SELECT SUM(RefundedAmount) FROM Ops) THEN 1 ELSE 0 END FROM Src s
    UNION ALL
    SELECT 5, 'Payment attempts all accounted for', CAST(s.SrcPayments AS varchar(20)),
           CAST((SELECT SUM(PaymentAttempts) FROM Ops) AS varchar(20)),
           CASE WHEN s.SrcPayments = (SELECT SUM(PaymentAttempts) FROM Ops) THEN 1 ELSE 0 END FROM Src s
    UNION ALL
    SELECT 6, 'AI view has one row per conversation', CAST(s.SrcConversations AS varchar(20)),
           CAST((SELECT COUNT(*) FROM Ai) AS varchar(20)),
           CASE WHEN s.SrcConversations = (SELECT COUNT(*) FROM Ai) THEN 1 ELSE 0 END FROM Src s
    UNION ALL
    SELECT 7, 'At least 1,000 appointments (demo data)', '>= 1000', CAST((SELECT COUNT(*) FROM Ops) AS varchar(20)),
           CASE WHEN @Slug <> 'nabd-bi-demo' OR (SELECT COUNT(*) FROM Ops) >= 1000 THEN 1 ELSE 0 END
    UNION ALL
    SELECT 8, 'At least 1,000 triage conversations (demo data)', '>= 1000', CAST((SELECT COUNT(*) FROM Ai) AS varchar(20)),
           CASE WHEN @Slug <> 'nabd-bi-demo' OR (SELECT COUNT(*) FROM Ai) >= 1000 THEN 1 ELSE 0 END
    UNION ALL
    SELECT 9, 'Data covers about six months', '>= 5 distinct months', CAST((SELECT COUNT(DISTINCT VisitMonth) FROM Ops WHERE IsBooking = 1) AS varchar(20)),
           CASE WHEN @Slug <> 'nabd-bi-demo' OR (SELECT COUNT(DISTINCT VisitMonth) FROM Ops WHERE IsBooking = 1) >= 5 THEN 1 ELSE 0 END
    UNION ALL
    SELECT 10, 'Every decided conversation has a known decision', '0',
           CAST((SELECT COUNT(*) FROM Ai WHERE IsDecided = 1 AND ReviewDecision = 'not_decided') AS varchar(20)),
           CASE WHEN (SELECT COUNT(*) FROM Ai WHERE IsDecided = 1 AND ReviewDecision = 'not_decided') = 0 THEN 1 ELSE 0 END
    UNION ALL
    SELECT 11, 'No negative review turnaround', '0',
           CAST((SELECT COUNT(*) FROM Ai WHERE ReviewTurnaroundMinutes < 0) AS varchar(20)),
           CASE WHEN (SELECT COUNT(*) FROM Ai WHERE ReviewTurnaroundMinutes < 0) = 0 THEN 1 ELSE 0 END
    UNION ALL
    SELECT 12, 'Symptoms: no duplicate symptom inside one conversation', '0',
           CAST((SELECT COUNT(*) - COUNT(DISTINCT CONCAT(ConversationId, '|', SymptomKey)) FROM Sym) AS varchar(20)),
           CASE WHEN (SELECT COUNT(*) - COUNT(DISTINCT CONCAT(ConversationId, '|', SymptomKey)) FROM Sym) = 0 THEN 1 ELSE 0 END
    UNION ALL
    SELECT 13, 'Symptoms mapped to a known group (share)', '>= 95% on demo data',
           CAST(CAST(100.0 * (SELECT SUM(IsKnownSymptom) FROM Sym) / NULLIF((SELECT COUNT(*) FROM Sym), 0) AS decimal(5, 1)) AS varchar(20)) + '%',
           CASE WHEN @Slug <> 'nabd-bi-demo' OR 100.0 * (SELECT SUM(IsKnownSymptom) FROM Sym) / NULLIF((SELECT COUNT(*) FROM Sym), 0) >= 95 THEN 1 ELSE 0 END
    UNION ALL
    SELECT 14, 'Rows from other clinics leaking into this slice', '0',
           CAST((SELECT COUNT(*) FROM Ops WHERE ClinicSlug <> @Slug) + (SELECT COUNT(*) FROM Ai WHERE ClinicSlug <> @Slug) AS varchar(20)),
           CASE WHEN (SELECT COUNT(*) FROM Ops WHERE ClinicSlug <> @Slug) + (SELECT COUNT(*) FROM Ai WHERE ClinicSlug <> @Slug) = 0 THEN 1 ELSE 0 END
) checks
ORDER BY Ord;

-- Headline numbers: Power BI's cards must show the same values for the same clinic and date range.
SELECT
    SUM(IsBooking)                                                                  AS TotalBookings,
    CAST(100.0 * SUM(IsCancelled) / NULLIF(SUM(IsBooking), 0) AS decimal(5, 1))     AS CancellationRatePct,
    CAST(100.0 * SUM(IsNoShow) / NULLIF(SUM(IsPastVisit), 0) AS decimal(5, 1))      AS NoShowRatePct,
    SUM(GrossRevenue)                                                               AS GrossRevenue,
    SUM(NetRevenue)                                                                 AS NetRevenue,
    CAST(100.0 * SUM(SuccessfulAttempts) / NULLIF(SUM(PaymentAttempts), 0) AS decimal(5, 1)) AS PaymentSuccessRatePct
FROM dbo.vw_Nabd_Operations_Revenue WHERE TenantId = @T;

SELECT
    COUNT(*)                                                                                       AS Conversations,
    CAST(100.0 * SUM(IsCorrectlyRouted) / NULLIF(SUM(RoutingEvaluable), 0) AS decimal(5, 1))       AS RoutingAccuracyPct,
    CAST(100.0 * SUM(CASE WHEN ReviewDecision = 'confirmed' THEN 1 ELSE 0 END) / NULLIF(SUM(IsDecided), 0) AS decimal(5, 1)) AS ConfirmedPct,
    CAST(100.0 * SUM(CASE WHEN ReviewDecision = 'edited' THEN 1 ELSE 0 END) / NULLIF(SUM(IsDecided), 0) AS decimal(5, 1))    AS EditedPct,
    CAST(100.0 * SUM(CASE WHEN ReviewDecision = 'appointment_required' THEN 1 ELSE 0 END) / NULLIF(SUM(IsDecided), 0) AS decimal(5, 1)) AS AppointmentRequiredPct
FROM dbo.vw_Nabd_AI_Triage_Performance WHERE TenantId = @T;

-- Repeat no-show patients (2 or more no-shows): should list the synthetic "repeat no-show" group.
SELECT TOP 15 o.PatientId, p.Name_En, SUM(o.IsNoShow) AS NoShows, SUM(o.IsPastVisit) AS PastVisits
FROM dbo.vw_Nabd_Operations_Revenue o JOIN dbo.Patients p ON p.Id = o.PatientId
WHERE o.TenantId = @T
GROUP BY o.PatientId, p.Name_En
HAVING SUM(o.IsNoShow) >= 2
ORDER BY NoShows DESC, PastVisits DESC;
