IF OBJECT_ID(N'[__EFMigrationsHistory]') IS NULL
BEGIN
    CREATE TABLE [__EFMigrationsHistory] (
        [MigrationId] nvarchar(150) NOT NULL,
        [ProductVersion] nvarchar(32) NOT NULL,
        CONSTRAINT [PK___EFMigrationsHistory] PRIMARY KEY ([MigrationId])
    );
END;
GO

BEGIN TRANSACTION;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE TABLE [ProcessedWebhooks] (
        [Id] uniqueidentifier NOT NULL,
        [Provider] varchar(32) NOT NULL,
        [IdempotencyKey] nvarchar(200) NOT NULL,
        [CreatedAt] datetime2 NOT NULL,
        [UpdatedAt] datetime2 NULL,
        CONSTRAINT [PK_ProcessedWebhooks] PRIMARY KEY ([Id])
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE TABLE [Tenants] (
        [Id] uniqueidentifier NOT NULL,
        [Slug] varchar(64) NOT NULL,
        [ContactEmail] nvarchar(254) NOT NULL,
        [ContactPhone] nvarchar(16) NOT NULL,
        [TimeZoneId] varchar(64) NOT NULL,
        [PowerBiUrl] nvarchar(1000) NULL,
        [IsActive] bit NOT NULL,
        [Branding_Language] varchar(32) NOT NULL,
        [Branding_LogoUrl] nvarchar(1000) NULL,
        [Branding_PrimaryColor] varchar(7) NOT NULL,
        [Branding_SecondaryColor] varchar(7) NOT NULL,
        [Branding_Theme] varchar(32) NOT NULL,
        [Name_Ar] nvarchar(200) NOT NULL,
        [Name_En] nvarchar(200) NOT NULL,
        [CreatedAt] datetime2 NOT NULL,
        [UpdatedAt] datetime2 NULL,
        [RowVersion] rowversion NOT NULL,
        CONSTRAINT [PK_Tenants] PRIMARY KEY ([Id])
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE TABLE [Branches] (
        [Id] uniqueidentifier NOT NULL,
        [Phone] nvarchar(16) NOT NULL,
        [IsActive] bit NOT NULL,
        [Address_Ar] nvarchar(1000) NOT NULL,
        [Address_En] nvarchar(1000) NOT NULL,
        [Name_Ar] nvarchar(200) NOT NULL,
        [Name_En] nvarchar(200) NOT NULL,
        [CreatedAt] datetime2 NOT NULL,
        [UpdatedAt] datetime2 NULL,
        [RowVersion] rowversion NOT NULL,
        [TenantId] uniqueidentifier NOT NULL,
        CONSTRAINT [PK_Branches] PRIMARY KEY ([Id]),
        CONSTRAINT [AK_Branches_TenantId_Id] UNIQUE ([TenantId], [Id]),
        CONSTRAINT [FK_Branches_Tenants_TenantId] FOREIGN KEY ([TenantId]) REFERENCES [Tenants] ([Id]) ON DELETE NO ACTION
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE TABLE [Exercises] (
        [Id] uniqueidentifier NOT NULL,
        [Key] varchar(64) NOT NULL,
        [TrackedJoint] varchar(64) NULL,
        [MinAngle] int NULL,
        [MaxAngle] int NULL,
        [IsActive] bit NOT NULL,
        [Instructions_Ar] nvarchar(1000) NOT NULL,
        [Instructions_En] nvarchar(1000) NOT NULL,
        [Name_Ar] nvarchar(200) NOT NULL,
        [Name_En] nvarchar(200) NOT NULL,
        [CreatedAt] datetime2 NOT NULL,
        [UpdatedAt] datetime2 NULL,
        [RowVersion] rowversion NOT NULL,
        [TenantId] uniqueidentifier NOT NULL,
        CONSTRAINT [PK_Exercises] PRIMARY KEY ([Id]),
        CONSTRAINT [AK_Exercises_TenantId_Id] UNIQUE ([TenantId], [Id]),
        CONSTRAINT [FK_Exercises_Tenants_TenantId] FOREIGN KEY ([TenantId]) REFERENCES [Tenants] ([Id]) ON DELETE NO ACTION
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE TABLE [Specialties] (
        [Id] uniqueidentifier NOT NULL,
        [Key] varchar(64) NOT NULL,
        [Icon] nvarchar(64) NOT NULL,
        [Module] varchar(32) NOT NULL,
        [IsActive] bit NOT NULL,
        [IsBookable] bit NOT NULL,
        [IsAiEnabled] bit NOT NULL,
        [QdrantCollectionName] varchar(64) NULL,
        [RagConfigurationKey] nvarchar(64) NULL,
        [Description_Ar] nvarchar(1000) NOT NULL,
        [Description_En] nvarchar(1000) NOT NULL,
        [Name_Ar] nvarchar(200) NOT NULL,
        [Name_En] nvarchar(200) NOT NULL,
        [CreatedAt] datetime2 NOT NULL,
        [UpdatedAt] datetime2 NULL,
        [RowVersion] rowversion NOT NULL,
        [TenantId] uniqueidentifier NOT NULL,
        CONSTRAINT [PK_Specialties] PRIMARY KEY ([Id]),
        CONSTRAINT [AK_Specialties_TenantId_Id] UNIQUE ([TenantId], [Id]),
        CONSTRAINT [CK_Specialties_AiNeedsCollection] CHECK ([IsAiEnabled] = 0 OR [QdrantCollectionName] IS NOT NULL),
        CONSTRAINT [FK_Specialties_Tenants_TenantId] FOREIGN KEY ([TenantId]) REFERENCES [Tenants] ([Id]) ON DELETE NO ACTION
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE TABLE [Users] (
        [Id] uniqueidentifier NOT NULL,
        [Email] nvarchar(254) NOT NULL,
        [PasswordHash] nvarchar(1000) NOT NULL,
        [Role] varchar(32) NOT NULL,
        [IsEmailConfirmed] bit NOT NULL,
        [IsActive] bit NOT NULL,
        [FailedLogins] int NOT NULL,
        [LockedUntil] datetime2 NULL,
        [LastLoginAt] datetime2 NULL,
        [SecurityStamp] uniqueidentifier NOT NULL,
        [DisplayName_Ar] nvarchar(200) NOT NULL,
        [DisplayName_En] nvarchar(200) NOT NULL,
        [CreatedAt] datetime2 NOT NULL,
        [UpdatedAt] datetime2 NULL,
        [RowVersion] rowversion NOT NULL,
        [TenantId] uniqueidentifier NOT NULL,
        CONSTRAINT [PK_Users] PRIMARY KEY ([Id]),
        CONSTRAINT [AK_Users_TenantId_Id] UNIQUE ([TenantId], [Id]),
        CONSTRAINT [FK_Users_Tenants_TenantId] FOREIGN KEY ([TenantId]) REFERENCES [Tenants] ([Id]) ON DELETE NO ACTION
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE TABLE [Doctors] (
        [Id] uniqueidentifier NOT NULL,
        [UserId] uniqueidentifier NOT NULL,
        [YearsOfExperience] int NOT NULL,
        [IsActive] bit NOT NULL,
        [Bio_Ar] nvarchar(4000) NOT NULL,
        [Bio_En] nvarchar(4000) NOT NULL,
        [ConsultationFee_Amount] decimal(12,2) NOT NULL,
        [ConsultationFee_Currency] char(3) NOT NULL,
        [Name_Ar] nvarchar(200) NOT NULL,
        [Name_En] nvarchar(200) NOT NULL,
        [Title_Ar] nvarchar(200) NOT NULL,
        [Title_En] nvarchar(200) NOT NULL,
        [CreatedAt] datetime2 NOT NULL,
        [UpdatedAt] datetime2 NULL,
        [RowVersion] rowversion NOT NULL,
        [TenantId] uniqueidentifier NOT NULL,
        CONSTRAINT [PK_Doctors] PRIMARY KEY ([Id]),
        CONSTRAINT [AK_Doctors_TenantId_Id] UNIQUE ([TenantId], [Id]),
        CONSTRAINT [FK_Doctors_Tenants_TenantId] FOREIGN KEY ([TenantId]) REFERENCES [Tenants] ([Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_Doctors_Users_TenantId_UserId] FOREIGN KEY ([TenantId], [UserId]) REFERENCES [Users] ([TenantId], [Id]) ON DELETE NO ACTION
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE TABLE [OtpCodes] (
        [Id] uniqueidentifier NOT NULL,
        [UserId] uniqueidentifier NOT NULL,
        [Purpose] varchar(32) NOT NULL,
        [CodeHash] varchar(200) NOT NULL,
        [SentAt] datetime2 NOT NULL,
        [ExpiresAt] datetime2 NOT NULL,
        [Attempts] int NOT NULL,
        [ConsumedAt] datetime2 NULL,
        [CreatedAt] datetime2 NOT NULL,
        [UpdatedAt] datetime2 NULL,
        [RowVersion] rowversion NOT NULL,
        [TenantId] uniqueidentifier NOT NULL,
        CONSTRAINT [PK_OtpCodes] PRIMARY KEY ([Id]),
        CONSTRAINT [FK_OtpCodes_Tenants_TenantId] FOREIGN KEY ([TenantId]) REFERENCES [Tenants] ([Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_OtpCodes_Users_TenantId_UserId] FOREIGN KEY ([TenantId], [UserId]) REFERENCES [Users] ([TenantId], [Id]) ON DELETE NO ACTION
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE TABLE [Patients] (
        [Id] uniqueidentifier NOT NULL,
        [UserId] uniqueidentifier NOT NULL,
        [DateOfBirth] date NOT NULL,
        [Gender] varchar(32) NOT NULL,
        [Phone] nvarchar(16) NULL,
        [Area] nvarchar(200) NULL,
        [BloodType] varchar(3) NULL,
        [Insurance_ProviderEn] nvarchar(200) NULL,
        [Insurance_ProviderAr] nvarchar(200) NULL,
        [Insurance_PolicyNumber] nvarchar(64) NULL,
        [Insurance_CoveragePercent] int NULL,
        [Insurance_ValidUntil] date NULL,
        [Name_Ar] nvarchar(200) NOT NULL,
        [Name_En] nvarchar(200) NOT NULL,
        [CreatedAt] datetime2 NOT NULL,
        [UpdatedAt] datetime2 NULL,
        [RowVersion] rowversion NOT NULL,
        [TenantId] uniqueidentifier NOT NULL,
        CONSTRAINT [PK_Patients] PRIMARY KEY ([Id]),
        CONSTRAINT [AK_Patients_TenantId_Id] UNIQUE ([TenantId], [Id]),
        CONSTRAINT [FK_Patients_Tenants_TenantId] FOREIGN KEY ([TenantId]) REFERENCES [Tenants] ([Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_Patients_Users_TenantId_UserId] FOREIGN KEY ([TenantId], [UserId]) REFERENCES [Users] ([TenantId], [Id]) ON DELETE NO ACTION
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE TABLE [RefreshTokens] (
        [Id] uniqueidentifier NOT NULL,
        [UserId] uniqueidentifier NOT NULL,
        [FamilyId] uniqueidentifier NOT NULL,
        [TokenHash] varchar(128) NOT NULL,
        [ExpiresAt] datetime2 NOT NULL,
        [RevokedAt] datetime2 NULL,
        [ReplacedById] uniqueidentifier NULL,
        [CreatedAt] datetime2 NOT NULL,
        [UpdatedAt] datetime2 NULL,
        [TenantId] uniqueidentifier NOT NULL,
        CONSTRAINT [PK_RefreshTokens] PRIMARY KEY ([Id]),
        CONSTRAINT [FK_RefreshTokens_Tenants_TenantId] FOREIGN KEY ([TenantId]) REFERENCES [Tenants] ([Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_RefreshTokens_Users_TenantId_UserId] FOREIGN KEY ([TenantId], [UserId]) REFERENCES [Users] ([TenantId], [Id]) ON DELETE NO ACTION
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE TABLE [Articles] (
        [Id] uniqueidentifier NOT NULL,
        [AuthorDoctorId] uniqueidentifier NOT NULL,
        [SpecialtyId] uniqueidentifier NOT NULL,
        [PublishedAt] datetime2 NOT NULL,
        [Body_Ar] nvarchar(max) NOT NULL,
        [Body_En] nvarchar(max) NOT NULL,
        [Title_Ar] nvarchar(200) NOT NULL,
        [Title_En] nvarchar(200) NOT NULL,
        [CreatedAt] datetime2 NOT NULL,
        [UpdatedAt] datetime2 NULL,
        [RowVersion] rowversion NOT NULL,
        [TenantId] uniqueidentifier NOT NULL,
        CONSTRAINT [PK_Articles] PRIMARY KEY ([Id]),
        CONSTRAINT [FK_Articles_Doctors_TenantId_AuthorDoctorId] FOREIGN KEY ([TenantId], [AuthorDoctorId]) REFERENCES [Doctors] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_Articles_Specialties_TenantId_SpecialtyId] FOREIGN KEY ([TenantId], [SpecialtyId]) REFERENCES [Specialties] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_Articles_Tenants_TenantId] FOREIGN KEY ([TenantId]) REFERENCES [Tenants] ([Id]) ON DELETE NO ACTION
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE TABLE [DoctorSchedules] (
        [Id] uniqueidentifier NOT NULL,
        [DoctorId] uniqueidentifier NOT NULL,
        [BranchId] uniqueidentifier NOT NULL,
        [Day] varchar(32) NOT NULL,
        [StartTime] time NOT NULL,
        [EndTime] time NOT NULL,
        [SlotMinutes] int NOT NULL,
        [CreatedAt] datetime2 NOT NULL,
        [UpdatedAt] datetime2 NULL,
        [TenantId] uniqueidentifier NOT NULL,
        CONSTRAINT [PK_DoctorSchedules] PRIMARY KEY ([Id]),
        CONSTRAINT [CK_DoctorSchedules_Times] CHECK ([EndTime] > [StartTime]),
        CONSTRAINT [FK_DoctorSchedules_Branches_TenantId_BranchId] FOREIGN KEY ([TenantId], [BranchId]) REFERENCES [Branches] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_DoctorSchedules_Doctors_DoctorId] FOREIGN KEY ([DoctorId]) REFERENCES [Doctors] ([Id]) ON DELETE CASCADE,
        CONSTRAINT [FK_DoctorSchedules_Tenants_TenantId] FOREIGN KEY ([TenantId]) REFERENCES [Tenants] ([Id]) ON DELETE NO ACTION
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE TABLE [DoctorSpecialties] (
        [Id] uniqueidentifier NOT NULL,
        [DoctorId] uniqueidentifier NOT NULL,
        [SpecialtyId] uniqueidentifier NOT NULL,
        [CreatedAt] datetime2 NOT NULL,
        [UpdatedAt] datetime2 NULL,
        [TenantId] uniqueidentifier NOT NULL,
        CONSTRAINT [PK_DoctorSpecialties] PRIMARY KEY ([Id]),
        CONSTRAINT [FK_DoctorSpecialties_Doctors_DoctorId] FOREIGN KEY ([DoctorId]) REFERENCES [Doctors] ([Id]) ON DELETE CASCADE,
        CONSTRAINT [FK_DoctorSpecialties_Specialties_TenantId_SpecialtyId] FOREIGN KEY ([TenantId], [SpecialtyId]) REFERENCES [Specialties] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_DoctorSpecialties_Tenants_TenantId] FOREIGN KEY ([TenantId]) REFERENCES [Tenants] ([Id]) ON DELETE NO ACTION
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE TABLE [DirectMessages] (
        [Id] uniqueidentifier NOT NULL,
        [PatientId] uniqueidentifier NOT NULL,
        [DoctorId] uniqueidentifier NOT NULL,
        [IsFromDoctor] bit NOT NULL,
        [Content] nvarchar(4000) NOT NULL,
        [SentAt] datetime2 NOT NULL,
        [ReadAt] datetime2 NULL,
        [CreatedAt] datetime2 NOT NULL,
        [UpdatedAt] datetime2 NULL,
        [TenantId] uniqueidentifier NOT NULL,
        CONSTRAINT [PK_DirectMessages] PRIMARY KEY ([Id]),
        CONSTRAINT [FK_DirectMessages_Doctors_TenantId_DoctorId] FOREIGN KEY ([TenantId], [DoctorId]) REFERENCES [Doctors] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_DirectMessages_Patients_TenantId_PatientId] FOREIGN KEY ([TenantId], [PatientId]) REFERENCES [Patients] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_DirectMessages_Tenants_TenantId] FOREIGN KEY ([TenantId]) REFERENCES [Tenants] ([Id]) ON DELETE NO ACTION
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE TABLE [ExercisePrescriptions] (
        [Id] uniqueidentifier NOT NULL,
        [PatientId] uniqueidentifier NOT NULL,
        [DoctorId] uniqueidentifier NOT NULL,
        [SpecialtyId] uniqueidentifier NOT NULL,
        [ExerciseId] uniqueidentifier NOT NULL,
        [Sets] int NOT NULL,
        [Reps] int NOT NULL,
        [IsActive] bit NOT NULL,
        [CreatedAt] datetime2 NOT NULL,
        [UpdatedAt] datetime2 NULL,
        [RowVersion] rowversion NOT NULL,
        [TenantId] uniqueidentifier NOT NULL,
        CONSTRAINT [PK_ExercisePrescriptions] PRIMARY KEY ([Id]),
        CONSTRAINT [AK_ExercisePrescriptions_TenantId_Id] UNIQUE ([TenantId], [Id]),
        CONSTRAINT [FK_ExercisePrescriptions_Doctors_TenantId_DoctorId] FOREIGN KEY ([TenantId], [DoctorId]) REFERENCES [Doctors] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_ExercisePrescriptions_Exercises_TenantId_ExerciseId] FOREIGN KEY ([TenantId], [ExerciseId]) REFERENCES [Exercises] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_ExercisePrescriptions_Patients_TenantId_PatientId] FOREIGN KEY ([TenantId], [PatientId]) REFERENCES [Patients] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_ExercisePrescriptions_Specialties_TenantId_SpecialtyId] FOREIGN KEY ([TenantId], [SpecialtyId]) REFERENCES [Specialties] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_ExercisePrescriptions_Tenants_TenantId] FOREIGN KEY ([TenantId]) REFERENCES [Tenants] ([Id]) ON DELETE NO ACTION
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE TABLE [MedicalFiles] (
        [Id] uniqueidentifier NOT NULL,
        [PatientId] uniqueidentifier NOT NULL,
        [UploadedByUserId] uniqueidentifier NOT NULL,
        [SpecialtyId] uniqueidentifier NULL,
        [Kind] varchar(32) NOT NULL,
        [FileName] nvarchar(200) NOT NULL,
        [ContentType] varchar(64) NOT NULL,
        [SizeBytes] bigint NOT NULL,
        [StorageKey] varchar(64) NOT NULL,
        [PatientNote] nvarchar(1000) NULL,
        [DoctorComment] nvarchar(4000) NULL,
        [ReviewedByDoctorId] uniqueidentifier NULL,
        [ReviewedAt] datetime2 NULL,
        [CreatedAt] datetime2 NOT NULL,
        [UpdatedAt] datetime2 NULL,
        [RowVersion] rowversion NOT NULL,
        [TenantId] uniqueidentifier NOT NULL,
        CONSTRAINT [PK_MedicalFiles] PRIMARY KEY ([Id]),
        CONSTRAINT [AK_MedicalFiles_TenantId_Id] UNIQUE ([TenantId], [Id]),
        CONSTRAINT [FK_MedicalFiles_Doctors_TenantId_ReviewedByDoctorId] FOREIGN KEY ([TenantId], [ReviewedByDoctorId]) REFERENCES [Doctors] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_MedicalFiles_Patients_TenantId_PatientId] FOREIGN KEY ([TenantId], [PatientId]) REFERENCES [Patients] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_MedicalFiles_Specialties_TenantId_SpecialtyId] FOREIGN KEY ([TenantId], [SpecialtyId]) REFERENCES [Specialties] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_MedicalFiles_Tenants_TenantId] FOREIGN KEY ([TenantId]) REFERENCES [Tenants] ([Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_MedicalFiles_Users_TenantId_UploadedByUserId] FOREIGN KEY ([TenantId], [UploadedByUserId]) REFERENCES [Users] ([TenantId], [Id]) ON DELETE NO ACTION
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE TABLE [PatientConditions] (
        [Id] uniqueidentifier NOT NULL,
        [PatientId] uniqueidentifier NOT NULL,
        [Kind] varchar(32) NOT NULL,
        [Name] nvarchar(200) NOT NULL,
        [Notes] nvarchar(1000) NULL,
        [CreatedAt] datetime2 NOT NULL,
        [UpdatedAt] datetime2 NULL,
        [TenantId] uniqueidentifier NOT NULL,
        CONSTRAINT [PK_PatientConditions] PRIMARY KEY ([Id]),
        CONSTRAINT [FK_PatientConditions_Patients_PatientId] FOREIGN KEY ([PatientId]) REFERENCES [Patients] ([Id]) ON DELETE CASCADE,
        CONSTRAINT [FK_PatientConditions_Tenants_TenantId] FOREIGN KEY ([TenantId]) REFERENCES [Tenants] ([Id]) ON DELETE NO ACTION
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE TABLE [PhysioSessions] (
        [Id] uniqueidentifier NOT NULL,
        [PatientId] uniqueidentifier NOT NULL,
        [ExercisePrescriptionId] uniqueidentifier NOT NULL,
        [SpecialtyId] uniqueidentifier NOT NULL,
        [Engine] varchar(32) NOT NULL,
        [CompletedAt] datetime2 NOT NULL,
        [SetsDone] int NOT NULL,
        [RepsDone] int NOT NULL,
        [PainLevel] int NOT NULL,
        [FormScore] int NULL,
        [ConfirmedByDoctorId] uniqueidentifier NULL,
        [ConfirmedAt] datetime2 NULL,
        [DoctorComment] nvarchar(1000) NULL,
        [CreatedAt] datetime2 NOT NULL,
        [UpdatedAt] datetime2 NULL,
        [RowVersion] rowversion NOT NULL,
        [TenantId] uniqueidentifier NOT NULL,
        CONSTRAINT [PK_PhysioSessions] PRIMARY KEY ([Id]),
        CONSTRAINT [FK_PhysioSessions_Doctors_TenantId_ConfirmedByDoctorId] FOREIGN KEY ([TenantId], [ConfirmedByDoctorId]) REFERENCES [Doctors] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_PhysioSessions_ExercisePrescriptions_TenantId_ExercisePrescriptionId] FOREIGN KEY ([TenantId], [ExercisePrescriptionId]) REFERENCES [ExercisePrescriptions] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_PhysioSessions_Patients_TenantId_PatientId] FOREIGN KEY ([TenantId], [PatientId]) REFERENCES [Patients] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_PhysioSessions_Specialties_TenantId_SpecialtyId] FOREIGN KEY ([TenantId], [SpecialtyId]) REFERENCES [Specialties] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_PhysioSessions_Tenants_TenantId] FOREIGN KEY ([TenantId]) REFERENCES [Tenants] ([Id]) ON DELETE NO ACTION
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE TABLE [RepMeasurements] (
        [Id] uniqueidentifier NOT NULL,
        [PhysioSessionId] uniqueidentifier NOT NULL,
        [RepNumber] int NOT NULL,
        [Joint] varchar(64) NOT NULL,
        [Angle] float NOT NULL,
        [IsCorrect] bit NOT NULL,
        [Feedback] nvarchar(200) NULL,
        [CreatedAt] datetime2 NOT NULL,
        [UpdatedAt] datetime2 NULL,
        [TenantId] uniqueidentifier NOT NULL,
        CONSTRAINT [PK_RepMeasurements] PRIMARY KEY ([Id]),
        CONSTRAINT [FK_RepMeasurements_PhysioSessions_PhysioSessionId] FOREIGN KEY ([PhysioSessionId]) REFERENCES [PhysioSessions] ([Id]) ON DELETE CASCADE,
        CONSTRAINT [FK_RepMeasurements_Tenants_TenantId] FOREIGN KEY ([TenantId]) REFERENCES [Tenants] ([Id]) ON DELETE NO ACTION
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE TABLE [Appointments] (
        [Id] uniqueidentifier NOT NULL,
        [PatientId] uniqueidentifier NOT NULL,
        [DoctorId] uniqueidentifier NOT NULL,
        [SpecialtyId] uniqueidentifier NOT NULL,
        [BranchId] uniqueidentifier NOT NULL,
        [ConversationId] uniqueidentifier NULL,
        [StartsAt] datetime2 NOT NULL,
        [EndsAt] datetime2 NOT NULL,
        [Status] varchar(32) NOT NULL,
        [HoldExpiresAt] datetime2 NULL,
        [ConfirmedAt] datetime2 NULL,
        [CancelledAt] datetime2 NULL,
        [CancellationReason] nvarchar(1000) NULL,
        [Fee_Amount] decimal(12,2) NOT NULL,
        [Fee_Currency] char(3) NOT NULL,
        [CreatedAt] datetime2 NOT NULL,
        [UpdatedAt] datetime2 NULL,
        [RowVersion] rowversion NOT NULL,
        [TenantId] uniqueidentifier NOT NULL,
        CONSTRAINT [PK_Appointments] PRIMARY KEY ([Id]),
        CONSTRAINT [AK_Appointments_TenantId_Id] UNIQUE ([TenantId], [Id]),
        CONSTRAINT [CK_Appointments_Times] CHECK ([EndsAt] > [StartsAt]),
        CONSTRAINT [FK_Appointments_Branches_TenantId_BranchId] FOREIGN KEY ([TenantId], [BranchId]) REFERENCES [Branches] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_Appointments_Doctors_TenantId_DoctorId] FOREIGN KEY ([TenantId], [DoctorId]) REFERENCES [Doctors] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_Appointments_Patients_TenantId_PatientId] FOREIGN KEY ([TenantId], [PatientId]) REFERENCES [Patients] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_Appointments_Specialties_TenantId_SpecialtyId] FOREIGN KEY ([TenantId], [SpecialtyId]) REFERENCES [Specialties] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_Appointments_Tenants_TenantId] FOREIGN KEY ([TenantId]) REFERENCES [Tenants] ([Id]) ON DELETE NO ACTION
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE TABLE [Conversations] (
        [Id] uniqueidentifier NOT NULL,
        [PatientId] uniqueidentifier NOT NULL,
        [SpecialtyId] uniqueidentifier NOT NULL,
        [SpecialtyKey] varchar(64) NOT NULL,
        [QdrantCollectionName] varchar(64) NOT NULL,
        [RagConfigurationKey] nvarchar(64) NULL,
        [Language] varchar(32) NOT NULL,
        [Status] varchar(32) NOT NULL,
        [Urgency] varchar(32) NOT NULL,
        [MessageCount] int NOT NULL,
        [LastActivityAt] datetime2 NOT NULL,
        [EndedAt] datetime2 NULL,
        [EndReason] varchar(32) NULL,
        [EmergencyRaisedAt] datetime2 NULL,
        [EmergencyEscalatedAt] datetime2 NULL,
        [EmergencyAcknowledgedAt] datetime2 NULL,
        [EmergencyAcknowledgedByUserId] uniqueidentifier NULL,
        [AppointmentId] uniqueidentifier NULL,
        [SpecialtyName_Ar] nvarchar(200) NOT NULL,
        [SpecialtyName_En] nvarchar(200) NOT NULL,
        [CreatedAt] datetime2 NOT NULL,
        [UpdatedAt] datetime2 NULL,
        [RowVersion] rowversion NOT NULL,
        [TenantId] uniqueidentifier NOT NULL,
        CONSTRAINT [PK_Conversations] PRIMARY KEY ([Id]),
        CONSTRAINT [AK_Conversations_TenantId_Id] UNIQUE ([TenantId], [Id]),
        CONSTRAINT [CK_Conversations_Status] CHECK ([Status] IN ('in_progress', 'pending_doctor_review', 'confirmed', 'edited', 'appointment_required', 'appointment_pending', 'appointment_confirmed')),
        CONSTRAINT [FK_Conversations_Appointments_TenantId_AppointmentId] FOREIGN KEY ([TenantId], [AppointmentId]) REFERENCES [Appointments] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_Conversations_Patients_TenantId_PatientId] FOREIGN KEY ([TenantId], [PatientId]) REFERENCES [Patients] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_Conversations_Specialties_TenantId_SpecialtyId] FOREIGN KEY ([TenantId], [SpecialtyId]) REFERENCES [Specialties] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_Conversations_Tenants_TenantId] FOREIGN KEY ([TenantId]) REFERENCES [Tenants] ([Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_Conversations_Users_TenantId_EmergencyAcknowledgedByUserId] FOREIGN KEY ([TenantId], [EmergencyAcknowledgedByUserId]) REFERENCES [Users] ([TenantId], [Id]) ON DELETE NO ACTION
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE TABLE [MedicalRecords] (
        [Id] uniqueidentifier NOT NULL,
        [PatientId] uniqueidentifier NOT NULL,
        [DoctorId] uniqueidentifier NOT NULL,
        [SpecialtyId] uniqueidentifier NOT NULL,
        [AppointmentId] uniqueidentifier NULL,
        [VisitDate] date NOT NULL,
        [Diagnosis] nvarchar(1000) NOT NULL,
        [Notes] nvarchar(4000) NULL,
        [CreatedAt] datetime2 NOT NULL,
        [UpdatedAt] datetime2 NULL,
        [RowVersion] rowversion NOT NULL,
        [TenantId] uniqueidentifier NOT NULL,
        CONSTRAINT [PK_MedicalRecords] PRIMARY KEY ([Id]),
        CONSTRAINT [AK_MedicalRecords_TenantId_Id] UNIQUE ([TenantId], [Id]),
        CONSTRAINT [FK_MedicalRecords_Appointments_TenantId_AppointmentId] FOREIGN KEY ([TenantId], [AppointmentId]) REFERENCES [Appointments] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_MedicalRecords_Doctors_TenantId_DoctorId] FOREIGN KEY ([TenantId], [DoctorId]) REFERENCES [Doctors] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_MedicalRecords_Patients_TenantId_PatientId] FOREIGN KEY ([TenantId], [PatientId]) REFERENCES [Patients] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_MedicalRecords_Specialties_TenantId_SpecialtyId] FOREIGN KEY ([TenantId], [SpecialtyId]) REFERENCES [Specialties] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_MedicalRecords_Tenants_TenantId] FOREIGN KEY ([TenantId]) REFERENCES [Tenants] ([Id]) ON DELETE NO ACTION
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE TABLE [Payments] (
        [Id] uniqueidentifier NOT NULL,
        [AppointmentId] uniqueidentifier NOT NULL,
        [PatientId] uniqueidentifier NOT NULL,
        [Method] varchar(32) NOT NULL,
        [Status] varchar(32) NOT NULL,
        [MerchantReference] varchar(64) NOT NULL,
        [ProviderIntentionId] varchar(200) NULL,
        [ProviderOrderId] varchar(200) NULL,
        [ProviderTransactionId] varchar(200) NULL,
        [FailureReason] nvarchar(1000) NULL,
        [PaidAt] datetime2 NULL,
        [RefundedAt] datetime2 NULL,
        [NeedsRefund] bit NOT NULL,
        [Amount_Amount] decimal(12,2) NOT NULL,
        [Amount_Currency] char(3) NOT NULL,
        [CreatedAt] datetime2 NOT NULL,
        [UpdatedAt] datetime2 NULL,
        [RowVersion] rowversion NOT NULL,
        [TenantId] uniqueidentifier NOT NULL,
        CONSTRAINT [PK_Payments] PRIMARY KEY ([Id]),
        CONSTRAINT [FK_Payments_Appointments_TenantId_AppointmentId] FOREIGN KEY ([TenantId], [AppointmentId]) REFERENCES [Appointments] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_Payments_Patients_TenantId_PatientId] FOREIGN KEY ([TenantId], [PatientId]) REFERENCES [Patients] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_Payments_Tenants_TenantId] FOREIGN KEY ([TenantId]) REFERENCES [Tenants] ([Id]) ON DELETE NO ACTION
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE TABLE [QueueTickets] (
        [Id] uniqueidentifier NOT NULL,
        [AppointmentId] uniqueidentifier NOT NULL,
        [DoctorId] uniqueidentifier NOT NULL,
        [PatientId] uniqueidentifier NOT NULL,
        [BranchId] uniqueidentifier NOT NULL,
        [Day] date NOT NULL,
        [Number] int NOT NULL,
        [Status] varchar(32) NOT NULL,
        [CalledAt] datetime2 NULL,
        [FinishedAt] datetime2 NULL,
        [CreatedAt] datetime2 NOT NULL,
        [UpdatedAt] datetime2 NULL,
        [RowVersion] rowversion NOT NULL,
        [TenantId] uniqueidentifier NOT NULL,
        CONSTRAINT [PK_QueueTickets] PRIMARY KEY ([Id]),
        CONSTRAINT [FK_QueueTickets_Appointments_TenantId_AppointmentId] FOREIGN KEY ([TenantId], [AppointmentId]) REFERENCES [Appointments] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_QueueTickets_Branches_TenantId_BranchId] FOREIGN KEY ([TenantId], [BranchId]) REFERENCES [Branches] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_QueueTickets_Doctors_TenantId_DoctorId] FOREIGN KEY ([TenantId], [DoctorId]) REFERENCES [Doctors] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_QueueTickets_Patients_TenantId_PatientId] FOREIGN KEY ([TenantId], [PatientId]) REFERENCES [Patients] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_QueueTickets_Tenants_TenantId] FOREIGN KEY ([TenantId]) REFERENCES [Tenants] ([Id]) ON DELETE NO ACTION
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE TABLE [ConversationMessages] (
        [Id] uniqueidentifier NOT NULL,
        [ConversationId] uniqueidentifier NOT NULL,
        [Sequence] int NOT NULL,
        [Role] varchar(32) NOT NULL,
        [Kind] varchar(32) NOT NULL,
        [Content] nvarchar(max) NULL,
        [MedicalFileId] uniqueidentifier NULL,
        [ClientMessageId] uniqueidentifier NULL,
        [SentAt] datetime2 NOT NULL,
        [CreatedAt] datetime2 NOT NULL,
        [UpdatedAt] datetime2 NULL,
        [TenantId] uniqueidentifier NOT NULL,
        [Sources] nvarchar(max) NULL,
        CONSTRAINT [PK_ConversationMessages] PRIMARY KEY ([Id]),
        CONSTRAINT [FK_ConversationMessages_Conversations_ConversationId] FOREIGN KEY ([ConversationId]) REFERENCES [Conversations] ([Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_ConversationMessages_MedicalFiles_TenantId_MedicalFileId] FOREIGN KEY ([TenantId], [MedicalFileId]) REFERENCES [MedicalFiles] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_ConversationMessages_Tenants_TenantId] FOREIGN KEY ([TenantId]) REFERENCES [Tenants] ([Id]) ON DELETE NO ACTION
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE TABLE [ConversationReviews] (
        [Id] uniqueidentifier NOT NULL,
        [ConversationId] uniqueidentifier NOT NULL,
        [AssignedDoctorId] uniqueidentifier NULL,
        [Overview] nvarchar(max) NULL,
        [PreliminaryAssessment] nvarchar(max) NULL,
        [Symptoms] nvarchar(max) NOT NULL,
        [MedicalHistory] nvarchar(max) NOT NULL,
        [Answers] nvarchar(max) NOT NULL,
        [Measurements] nvarchar(max) NOT NULL,
        [Recommendations] nvarchar(max) NOT NULL,
        [WarningSigns] nvarchar(max) NOT NULL,
        [OriginalAiResponse] nvarchar(max) NULL,
        [EditedResponse] nvarchar(max) NULL,
        [Decision] varchar(32) NULL,
        [DecisionReason] nvarchar(4000) NULL,
        [ReviewedByDoctorId] uniqueidentifier NULL,
        [ReviewedAt] datetime2 NULL,
        [CreatedAt] datetime2 NOT NULL,
        [UpdatedAt] datetime2 NULL,
        [TenantId] uniqueidentifier NOT NULL,
        CONSTRAINT [PK_ConversationReviews] PRIMARY KEY ([Id]),
        CONSTRAINT [FK_ConversationReviews_Conversations_ConversationId] FOREIGN KEY ([ConversationId]) REFERENCES [Conversations] ([Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_ConversationReviews_Doctors_TenantId_AssignedDoctorId] FOREIGN KEY ([TenantId], [AssignedDoctorId]) REFERENCES [Doctors] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_ConversationReviews_Doctors_TenantId_ReviewedByDoctorId] FOREIGN KEY ([TenantId], [ReviewedByDoctorId]) REFERENCES [Doctors] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_ConversationReviews_Tenants_TenantId] FOREIGN KEY ([TenantId]) REFERENCES [Tenants] ([Id]) ON DELETE NO ACTION
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE TABLE [Notifications] (
        [Id] uniqueidentifier NOT NULL,
        [UserId] uniqueidentifier NOT NULL,
        [Kind] varchar(32) NOT NULL,
        [ConversationId] uniqueidentifier NULL,
        [AppointmentId] uniqueidentifier NULL,
        [ReadAt] datetime2 NULL,
        [Body_Ar] nvarchar(1000) NOT NULL,
        [Body_En] nvarchar(1000) NOT NULL,
        [CreatedAt] datetime2 NOT NULL,
        [UpdatedAt] datetime2 NULL,
        [RowVersion] rowversion NOT NULL,
        [TenantId] uniqueidentifier NOT NULL,
        CONSTRAINT [PK_Notifications] PRIMARY KEY ([Id]),
        CONSTRAINT [FK_Notifications_Appointments_TenantId_AppointmentId] FOREIGN KEY ([TenantId], [AppointmentId]) REFERENCES [Appointments] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_Notifications_Conversations_TenantId_ConversationId] FOREIGN KEY ([TenantId], [ConversationId]) REFERENCES [Conversations] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_Notifications_Tenants_TenantId] FOREIGN KEY ([TenantId]) REFERENCES [Tenants] ([Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_Notifications_Users_TenantId_UserId] FOREIGN KEY ([TenantId], [UserId]) REFERENCES [Users] ([TenantId], [Id]) ON DELETE NO ACTION
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE TABLE [Prescriptions] (
        [Id] uniqueidentifier NOT NULL,
        [SeriesId] uniqueidentifier NOT NULL,
        [Version] int NOT NULL,
        [Status] varchar(32) NOT NULL,
        [PatientId] uniqueidentifier NOT NULL,
        [DoctorId] uniqueidentifier NOT NULL,
        [SpecialtyId] uniqueidentifier NOT NULL,
        [MedicalRecordId] uniqueidentifier NULL,
        [IssuedAt] datetime2 NOT NULL,
        [Diagnosis] nvarchar(1000) NOT NULL,
        [Notes] nvarchar(4000) NULL,
        [RevisionReason] nvarchar(1000) NULL,
        [CancellationReason] nvarchar(1000) NULL,
        [CreatedAt] datetime2 NOT NULL,
        [UpdatedAt] datetime2 NULL,
        [RowVersion] rowversion NOT NULL,
        [TenantId] uniqueidentifier NOT NULL,
        CONSTRAINT [PK_Prescriptions] PRIMARY KEY ([Id]),
        CONSTRAINT [FK_Prescriptions_Doctors_TenantId_DoctorId] FOREIGN KEY ([TenantId], [DoctorId]) REFERENCES [Doctors] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_Prescriptions_MedicalRecords_TenantId_MedicalRecordId] FOREIGN KEY ([TenantId], [MedicalRecordId]) REFERENCES [MedicalRecords] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_Prescriptions_Patients_TenantId_PatientId] FOREIGN KEY ([TenantId], [PatientId]) REFERENCES [Patients] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_Prescriptions_Specialties_TenantId_SpecialtyId] FOREIGN KEY ([TenantId], [SpecialtyId]) REFERENCES [Specialties] ([TenantId], [Id]) ON DELETE NO ACTION,
        CONSTRAINT [FK_Prescriptions_Tenants_TenantId] FOREIGN KEY ([TenantId]) REFERENCES [Tenants] ([Id]) ON DELETE NO ACTION
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE TABLE [OrderedTests] (
        [Id] uniqueidentifier NOT NULL,
        [PrescriptionId] uniqueidentifier NOT NULL,
        [Name] nvarchar(200) NOT NULL,
        [Kind] varchar(32) NOT NULL,
        [CreatedAt] datetime2 NOT NULL,
        [UpdatedAt] datetime2 NULL,
        [TenantId] uniqueidentifier NOT NULL,
        CONSTRAINT [PK_OrderedTests] PRIMARY KEY ([Id]),
        CONSTRAINT [FK_OrderedTests_Prescriptions_PrescriptionId] FOREIGN KEY ([PrescriptionId]) REFERENCES [Prescriptions] ([Id]) ON DELETE CASCADE,
        CONSTRAINT [FK_OrderedTests_Tenants_TenantId] FOREIGN KEY ([TenantId]) REFERENCES [Tenants] ([Id]) ON DELETE NO ACTION
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE TABLE [PrescriptionItems] (
        [Id] uniqueidentifier NOT NULL,
        [PrescriptionId] uniqueidentifier NOT NULL,
        [Position] int NOT NULL,
        [Name] nvarchar(200) NOT NULL,
        [Dosage] nvarchar(200) NOT NULL,
        [Frequency] nvarchar(200) NOT NULL,
        [Duration] nvarchar(200) NULL,
        [Instructions] nvarchar(1000) NULL,
        [CreatedAt] datetime2 NOT NULL,
        [UpdatedAt] datetime2 NULL,
        [TenantId] uniqueidentifier NOT NULL,
        CONSTRAINT [PK_PrescriptionItems] PRIMARY KEY ([Id]),
        CONSTRAINT [FK_PrescriptionItems_Prescriptions_PrescriptionId] FOREIGN KEY ([PrescriptionId]) REFERENCES [Prescriptions] ([Id]) ON DELETE CASCADE,
        CONSTRAINT [FK_PrescriptionItems_Tenants_TenantId] FOREIGN KEY ([TenantId]) REFERENCES [Tenants] ([Id]) ON DELETE NO ACTION
    );
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    EXEC(N'CREATE INDEX [IX_Appointments_HoldExpiresAt] ON [Appointments] ([HoldExpiresAt]) WHERE [Status] = ''held''');
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_Appointments_TenantId_BranchId] ON [Appointments] ([TenantId], [BranchId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_Appointments_TenantId_ConversationId] ON [Appointments] ([TenantId], [ConversationId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_Appointments_TenantId_DoctorId] ON [Appointments] ([TenantId], [DoctorId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_Appointments_TenantId_PatientId] ON [Appointments] ([TenantId], [PatientId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_Appointments_TenantId_SpecialtyId] ON [Appointments] ([TenantId], [SpecialtyId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_Appointments_TenantId_StartsAt] ON [Appointments] ([TenantId], [StartsAt]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    EXEC(N'CREATE UNIQUE INDEX [UX_Appointments_Doctor_Live] ON [Appointments] ([DoctorId], [StartsAt]) WHERE [Status] IN (''held'', ''confirmed'')');
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    EXEC(N'CREATE UNIQUE INDEX [UX_Appointments_Patient_Live] ON [Appointments] ([PatientId], [StartsAt]) WHERE [Status] IN (''held'', ''confirmed'')');
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_Articles_TenantId_AuthorDoctorId] ON [Articles] ([TenantId], [AuthorDoctorId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_Articles_TenantId_PublishedAt] ON [Articles] ([TenantId], [PublishedAt]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_Articles_TenantId_SpecialtyId] ON [Articles] ([TenantId], [SpecialtyId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    EXEC(N'CREATE UNIQUE INDEX [IX_ConversationMessages_ConversationId_ClientMessageId] ON [ConversationMessages] ([ConversationId], [ClientMessageId]) WHERE [ClientMessageId] IS NOT NULL');
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE UNIQUE INDEX [IX_ConversationMessages_ConversationId_Sequence] ON [ConversationMessages] ([ConversationId], [Sequence]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_ConversationMessages_TenantId_MedicalFileId] ON [ConversationMessages] ([TenantId], [MedicalFileId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE UNIQUE INDEX [IX_ConversationReviews_ConversationId] ON [ConversationReviews] ([ConversationId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_ConversationReviews_TenantId_AssignedDoctorId] ON [ConversationReviews] ([TenantId], [AssignedDoctorId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_ConversationReviews_TenantId_ReviewedByDoctorId] ON [ConversationReviews] ([TenantId], [ReviewedByDoctorId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    EXEC(N'CREATE INDEX [IX_Conversations_EmergencyRaisedAt] ON [Conversations] ([EmergencyRaisedAt]) WHERE [EmergencyRaisedAt] IS NOT NULL AND [EmergencyAcknowledgedAt] IS NULL');
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_Conversations_TenantId_AppointmentId] ON [Conversations] ([TenantId], [AppointmentId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_Conversations_TenantId_EmergencyAcknowledgedByUserId] ON [Conversations] ([TenantId], [EmergencyAcknowledgedByUserId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_Conversations_TenantId_PatientId_LastActivityAt] ON [Conversations] ([TenantId], [PatientId], [LastActivityAt]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_Conversations_TenantId_SpecialtyId_Status_EndedAt] ON [Conversations] ([TenantId], [SpecialtyId], [Status], [EndedAt]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_DirectMessages_TenantId_DoctorId] ON [DirectMessages] ([TenantId], [DoctorId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_DirectMessages_TenantId_PatientId_DoctorId_SentAt] ON [DirectMessages] ([TenantId], [PatientId], [DoctorId], [SentAt]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE UNIQUE INDEX [IX_Doctors_TenantId_UserId] ON [Doctors] ([TenantId], [UserId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE UNIQUE INDEX [IX_DoctorSchedules_DoctorId_Day_StartTime] ON [DoctorSchedules] ([DoctorId], [Day], [StartTime]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_DoctorSchedules_TenantId_BranchId] ON [DoctorSchedules] ([TenantId], [BranchId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE UNIQUE INDEX [IX_DoctorSpecialties_DoctorId_SpecialtyId] ON [DoctorSpecialties] ([DoctorId], [SpecialtyId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_DoctorSpecialties_TenantId_SpecialtyId] ON [DoctorSpecialties] ([TenantId], [SpecialtyId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_ExercisePrescriptions_TenantId_DoctorId] ON [ExercisePrescriptions] ([TenantId], [DoctorId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_ExercisePrescriptions_TenantId_ExerciseId] ON [ExercisePrescriptions] ([TenantId], [ExerciseId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_ExercisePrescriptions_TenantId_PatientId_IsActive] ON [ExercisePrescriptions] ([TenantId], [PatientId], [IsActive]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_ExercisePrescriptions_TenantId_SpecialtyId] ON [ExercisePrescriptions] ([TenantId], [SpecialtyId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE UNIQUE INDEX [IX_Exercises_TenantId_Key] ON [Exercises] ([TenantId], [Key]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE UNIQUE INDEX [IX_MedicalFiles_StorageKey] ON [MedicalFiles] ([StorageKey]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_MedicalFiles_TenantId_PatientId_CreatedAt] ON [MedicalFiles] ([TenantId], [PatientId], [CreatedAt]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_MedicalFiles_TenantId_ReviewedByDoctorId] ON [MedicalFiles] ([TenantId], [ReviewedByDoctorId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_MedicalFiles_TenantId_SpecialtyId] ON [MedicalFiles] ([TenantId], [SpecialtyId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_MedicalFiles_TenantId_UploadedByUserId] ON [MedicalFiles] ([TenantId], [UploadedByUserId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_MedicalRecords_TenantId_AppointmentId] ON [MedicalRecords] ([TenantId], [AppointmentId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_MedicalRecords_TenantId_DoctorId] ON [MedicalRecords] ([TenantId], [DoctorId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_MedicalRecords_TenantId_PatientId_VisitDate] ON [MedicalRecords] ([TenantId], [PatientId], [VisitDate]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_MedicalRecords_TenantId_SpecialtyId] ON [MedicalRecords] ([TenantId], [SpecialtyId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_Notifications_TenantId_AppointmentId] ON [Notifications] ([TenantId], [AppointmentId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_Notifications_TenantId_ConversationId] ON [Notifications] ([TenantId], [ConversationId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_Notifications_TenantId_UserId_ReadAt_CreatedAt] ON [Notifications] ([TenantId], [UserId], [ReadAt], [CreatedAt]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_OrderedTests_PrescriptionId] ON [OrderedTests] ([PrescriptionId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_OrderedTests_TenantId] ON [OrderedTests] ([TenantId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_OtpCodes_TenantId_UserId_Purpose_SentAt] ON [OtpCodes] ([TenantId], [UserId], [Purpose], [SentAt]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE UNIQUE INDEX [IX_PatientConditions_PatientId_Kind_Name] ON [PatientConditions] ([PatientId], [Kind], [Name]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_PatientConditions_TenantId] ON [PatientConditions] ([TenantId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE UNIQUE INDEX [IX_Patients_TenantId_UserId] ON [Patients] ([TenantId], [UserId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE UNIQUE INDEX [IX_Payments_MerchantReference] ON [Payments] ([MerchantReference]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    EXEC(N'CREATE UNIQUE INDEX [IX_Payments_ProviderTransactionId] ON [Payments] ([ProviderTransactionId]) WHERE [ProviderTransactionId] IS NOT NULL');
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_Payments_TenantId_AppointmentId] ON [Payments] ([TenantId], [AppointmentId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_Payments_TenantId_PatientId] ON [Payments] ([TenantId], [PatientId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_PhysioSessions_TenantId_ConfirmedByDoctorId] ON [PhysioSessions] ([TenantId], [ConfirmedByDoctorId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_PhysioSessions_TenantId_ExercisePrescriptionId] ON [PhysioSessions] ([TenantId], [ExercisePrescriptionId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_PhysioSessions_TenantId_PatientId_CompletedAt] ON [PhysioSessions] ([TenantId], [PatientId], [CompletedAt]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_PhysioSessions_TenantId_SpecialtyId] ON [PhysioSessions] ([TenantId], [SpecialtyId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_PrescriptionItems_PrescriptionId] ON [PrescriptionItems] ([PrescriptionId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_PrescriptionItems_TenantId] ON [PrescriptionItems] ([TenantId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE UNIQUE INDEX [IX_Prescriptions_SeriesId_Version] ON [Prescriptions] ([SeriesId], [Version]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_Prescriptions_TenantId_DoctorId] ON [Prescriptions] ([TenantId], [DoctorId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_Prescriptions_TenantId_MedicalRecordId] ON [Prescriptions] ([TenantId], [MedicalRecordId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_Prescriptions_TenantId_PatientId_IssuedAt] ON [Prescriptions] ([TenantId], [PatientId], [IssuedAt]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_Prescriptions_TenantId_SpecialtyId] ON [Prescriptions] ([TenantId], [SpecialtyId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE UNIQUE INDEX [IX_ProcessedWebhooks_Provider_IdempotencyKey] ON [ProcessedWebhooks] ([Provider], [IdempotencyKey]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE UNIQUE INDEX [IX_QueueTickets_DoctorId_Day_Number] ON [QueueTickets] ([DoctorId], [Day], [Number]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE UNIQUE INDEX [IX_QueueTickets_TenantId_AppointmentId_Day] ON [QueueTickets] ([TenantId], [AppointmentId], [Day]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_QueueTickets_TenantId_BranchId] ON [QueueTickets] ([TenantId], [BranchId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_QueueTickets_TenantId_DoctorId] ON [QueueTickets] ([TenantId], [DoctorId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_QueueTickets_TenantId_PatientId] ON [QueueTickets] ([TenantId], [PatientId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_RefreshTokens_FamilyId] ON [RefreshTokens] ([FamilyId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_RefreshTokens_TenantId_UserId] ON [RefreshTokens] ([TenantId], [UserId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE UNIQUE INDEX [IX_RefreshTokens_TokenHash] ON [RefreshTokens] ([TokenHash]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_RepMeasurements_PhysioSessionId] ON [RepMeasurements] ([PhysioSessionId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE INDEX [IX_RepMeasurements_TenantId] ON [RepMeasurements] ([TenantId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    EXEC(N'CREATE UNIQUE INDEX [IX_Specialties_QdrantCollectionName] ON [Specialties] ([QdrantCollectionName]) WHERE [QdrantCollectionName] IS NOT NULL');
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE UNIQUE INDEX [IX_Specialties_TenantId_Key] ON [Specialties] ([TenantId], [Key]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE UNIQUE INDEX [IX_Tenants_Slug] ON [Tenants] ([Slug]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    CREATE UNIQUE INDEX [IX_Users_TenantId_Email] ON [Users] ([TenantId], [Email]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    ALTER TABLE [Appointments] ADD CONSTRAINT [FK_Appointments_Conversations_TenantId_ConversationId] FOREIGN KEY ([TenantId], [ConversationId]) REFERENCES [Conversations] ([TenantId], [Id]) ON DELETE NO ACTION;
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219221347_InitialCreate'
)
BEGIN
    INSERT INTO [__EFMigrationsHistory] ([MigrationId], [ProductVersion])
    VALUES (N'20261219221347_InitialCreate', N'8.0.34');
END;
GO

COMMIT;
GO

BEGIN TRANSACTION;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219223146_AddSignInSafety'
)
BEGIN
    ALTER TABLE [RefreshTokens] ADD [SecurityStamp] uniqueidentifier NOT NULL DEFAULT '00000000-0000-0000-0000-000000000000';
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219223146_AddSignInSafety'
)
BEGIN
    ALTER TABLE [OtpCodes] ADD [SendCount] int NOT NULL DEFAULT 0;
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219223146_AddSignInSafety'
)
BEGIN
    INSERT INTO [__EFMigrationsHistory] ([MigrationId], [ProductVersion])
    VALUES (N'20261219223146_AddSignInSafety', N'8.0.34');
END;
GO

COMMIT;
GO

BEGIN TRANSACTION;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219224534_AddBookingIndexes'
)
BEGIN
    EXEC(N'CREATE UNIQUE INDEX [UX_QueueTickets_InConsultation] ON [QueueTickets] ([DoctorId], [Day]) WHERE [Status] = ''in_consultation''');
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219224534_AddBookingIndexes'
)
BEGIN
    EXEC(N'CREATE UNIQUE INDEX [IX_Payments_ProviderOrderId] ON [Payments] ([ProviderOrderId]) WHERE [ProviderOrderId] IS NOT NULL');
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261219224534_AddBookingIndexes'
)
BEGIN
    INSERT INTO [__EFMigrationsHistory] ([MigrationId], [ProductVersion])
    VALUES (N'20261219224534_AddBookingIndexes', N'8.0.34');
END;
GO

COMMIT;
GO

BEGIN TRANSACTION;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261220144610_LinkAiReplies'
)
BEGIN
    ALTER TABLE [ConversationMessages] ADD [InReplyToId] uniqueidentifier NULL;
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261220144610_LinkAiReplies'
)
BEGIN
    EXEC(N'CREATE UNIQUE INDEX [IX_ConversationMessages_ConversationId_InReplyToId] ON [ConversationMessages] ([ConversationId], [InReplyToId]) WHERE [InReplyToId] IS NOT NULL');
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261220144610_LinkAiReplies'
)
BEGIN
    INSERT INTO [__EFMigrationsHistory] ([MigrationId], [ProductVersion])
    VALUES (N'20261220144610_LinkAiReplies', N'8.0.34');
END;
GO

COMMIT;
GO

BEGIN TRANSACTION;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261221144900_AiSummaryAttempts'
)
BEGIN
    ALTER TABLE [ConversationReviews] ADD [SummaryAttempts] int NOT NULL DEFAULT 0;
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261221144900_AiSummaryAttempts'
)
BEGIN
    ALTER TABLE [ConversationReviews] ADD [SummaryRequestedAt] datetime2 NULL;
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261221144900_AiSummaryAttempts'
)
BEGIN
    INSERT INTO [__EFMigrationsHistory] ([MigrationId], [ProductVersion])
    VALUES (N'20261221144900_AiSummaryAttempts', N'8.0.34');
END;
GO

COMMIT;
GO

BEGIN TRANSACTION;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261221194728_MessageFilesAndArticleCovers'
)
BEGIN
    ALTER TABLE [DirectMessages] ADD [MedicalFileId] uniqueidentifier NULL;
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261221194728_MessageFilesAndArticleCovers'
)
BEGIN
    DECLARE @var0 sysname;
    SELECT @var0 = [d].[name]
    FROM [sys].[default_constraints] [d]
    INNER JOIN [sys].[columns] [c] ON [d].[parent_column_id] = [c].[column_id] AND [d].[parent_object_id] = [c].[object_id]
    WHERE ([d].[parent_object_id] = OBJECT_ID(N'[Articles]') AND [c].[name] = N'SpecialtyId');
    IF @var0 IS NOT NULL EXEC(N'ALTER TABLE [Articles] DROP CONSTRAINT [' + @var0 + '];');
    ALTER TABLE [Articles] ALTER COLUMN [SpecialtyId] uniqueidentifier NULL;
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261221194728_MessageFilesAndArticleCovers'
)
BEGIN
    ALTER TABLE [Articles] ADD [CoverContentType] varchar(32) NULL;
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261221194728_MessageFilesAndArticleCovers'
)
BEGIN
    ALTER TABLE [Articles] ADD [CoverKey] varchar(32) NULL;
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261221194728_MessageFilesAndArticleCovers'
)
BEGIN
    CREATE INDEX [IX_DirectMessages_TenantId_MedicalFileId] ON [DirectMessages] ([TenantId], [MedicalFileId]);
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261221194728_MessageFilesAndArticleCovers'
)
BEGIN
    ALTER TABLE [DirectMessages] ADD CONSTRAINT [FK_DirectMessages_MedicalFiles_TenantId_MedicalFileId] FOREIGN KEY ([TenantId], [MedicalFileId]) REFERENCES [MedicalFiles] ([TenantId], [Id]) ON DELETE NO ACTION;
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261221194728_MessageFilesAndArticleCovers'
)
BEGIN
    INSERT INTO [__EFMigrationsHistory] ([MigrationId], [ProductVersion])
    VALUES (N'20261221194728_MessageFilesAndArticleCovers', N'8.0.34');
END;
GO

COMMIT;
GO

BEGIN TRANSACTION;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261223160735_MessageDeliveredAt'
)
BEGIN
    ALTER TABLE [DirectMessages] ADD [DeliveredAt] datetime2 NULL;
END;
GO

IF NOT EXISTS (
    SELECT * FROM [__EFMigrationsHistory]
    WHERE [MigrationId] = N'20261223160735_MessageDeliveredAt'
)
BEGIN
    INSERT INTO [__EFMigrationsHistory] ([MigrationId], [ProductVersion])
    VALUES (N'20261223160735_MessageDeliveredAt', N'8.0.34');
END;
GO

COMMIT;
GO

