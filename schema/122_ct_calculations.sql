-- ============================================================
-- 122 CT CALCULATIONS — a standalone day book for the CT room
-- Mirrors CtDbContext (1Rad.Infrastructure/CtCalc).
--
-- Not linked to any other 1Rad table on purpose: the CT pages at /ct have their
-- own shared sign-in, their own people and devices, and their own data.
--
--  • CtSettings         — one row: the shared sign-in ID, its password hash (NULL until
--                          the first sign-in, when the API stores the hash of the default
--                          password) and the reporting fee (% of net revenue).
--  • CtPeople           — names of the people who use the pages (picked once per device).
--  • CtDevices          — each browser that has signed in: a hashed device secret, a name,
--                          who last used it, and whether it is blocked.
--  • CtSessions         — signed-in sessions (hashed tokens), tied to a device and a person.
--  • CtStudies          — saved studies with their usual rate (NCCT Head, CECT Abdomen …).
--  • CtRevenueEntries   — one row per patient: who, which study, the money.
--  • CtConstantCosts    — monthly costs (rent, salaries, EMI …). A change of amount closes
--                          the old row (ToMonth) and opens a new one, so past months keep
--                          the amount they had. SeriesId groups the versions of one cost.
--  • CtExpenses         — money paid out. A payment of a monthly cost carries
--                          ConstantCostId + ForMonth (one payment per cost per month).
--  • CtActivityLog      — append-only: every sign-in, addition, change and deletion with
--                          the person and device. A trigger refuses UPDATE and DELETE.
--
-- Deleting a patient row or an expense only sets IsDeleted, so it can be restored.
-- Safe to run more than once.
-- Rollback: rollback/122_rollback_ct_calculations.sql
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO
SET NOCOUNT ON;

IF OBJECT_ID('dbo.CtSettings', 'U') IS NULL
    CREATE TABLE dbo.CtSettings (
        Id                  INT            NOT NULL CONSTRAINT PK_CtSettings PRIMARY KEY,
        LoginId             NVARCHAR(100)  NOT NULL CONSTRAINT DF_CtSettings_LoginId DEFAULT N'admin@123',
        PasswordHash        NVARCHAR(200)  NULL,
        ReportingFeePercent DECIMAL(5,2)   NOT NULL CONSTRAINT DF_CtSettings_Fee DEFAULT 20,
        UpdatedAt           DATETIME2      NOT NULL CONSTRAINT DF_CtSettings_UpdatedAt DEFAULT SYSUTCDATETIME(),
        UpdatedByName       NVARCHAR(100)  NULL,
        CONSTRAINT CK_CtSettings_Single CHECK (Id = 1),
        CONSTRAINT CK_CtSettings_Fee CHECK (ReportingFeePercent >= 0 AND ReportingFeePercent <= 100)
    );
IF NOT EXISTS (SELECT 1 FROM dbo.CtSettings WHERE Id = 1)
    INSERT INTO dbo.CtSettings (Id) VALUES (1);

IF OBJECT_ID('dbo.CtPeople', 'U') IS NULL
    CREATE TABLE dbo.CtPeople (
        PersonId   UNIQUEIDENTIFIER NOT NULL CONSTRAINT PK_CtPeople PRIMARY KEY CONSTRAINT DF_CtPeople_Id DEFAULT NEWID(),
        Name       NVARCHAR(100)    NOT NULL,
        IsActive   BIT              NOT NULL CONSTRAINT DF_CtPeople_IsActive DEFAULT 1,
        CreatedAt  DATETIME2        NOT NULL CONSTRAINT DF_CtPeople_CreatedAt DEFAULT SYSUTCDATETIME()
    );
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_CtPeople_Name' AND object_id = OBJECT_ID('dbo.CtPeople'))
    CREATE UNIQUE INDEX UX_CtPeople_Name ON dbo.CtPeople (Name);

IF OBJECT_ID('dbo.CtDevices', 'U') IS NULL
    CREATE TABLE dbo.CtDevices (
        DeviceId       UNIQUEIDENTIFIER NOT NULL CONSTRAINT PK_CtDevices PRIMARY KEY,
        SecretHash     CHAR(64)         NOT NULL,
        Name           NVARCHAR(100)    NOT NULL,
        Platform       NVARCHAR(100)    NULL,      -- e.g. "Chrome on Android"
        UserAgent      NVARCHAR(400)    NULL,
        LastPersonId   UNIQUEIDENTIFIER NULL,
        FirstSeenAt    DATETIME2        NOT NULL CONSTRAINT DF_CtDevices_FirstSeen DEFAULT SYSUTCDATETIME(),
        LastSeenAt     DATETIME2        NOT NULL CONSTRAINT DF_CtDevices_LastSeen DEFAULT SYSUTCDATETIME(),
        IsBlocked      BIT              NOT NULL CONSTRAINT DF_CtDevices_IsBlocked DEFAULT 0,
        BlockedAt      DATETIME2        NULL,
        BlockedByName  NVARCHAR(100)    NULL,
        CONSTRAINT FK_CtDevices_LastPerson FOREIGN KEY (LastPersonId) REFERENCES dbo.CtPeople (PersonId)
    );

IF OBJECT_ID('dbo.CtSessions', 'U') IS NULL
    CREATE TABLE dbo.CtSessions (
        SessionId   UNIQUEIDENTIFIER NOT NULL CONSTRAINT PK_CtSessions PRIMARY KEY,
        TokenHash   CHAR(64)         NOT NULL,
        DeviceId    UNIQUEIDENTIFIER NOT NULL,
        PersonId    UNIQUEIDENTIFIER NULL,
        CreatedAt   DATETIME2        NOT NULL CONSTRAINT DF_CtSessions_CreatedAt DEFAULT SYSUTCDATETIME(),
        LastSeenAt  DATETIME2        NOT NULL CONSTRAINT DF_CtSessions_LastSeen DEFAULT SYSUTCDATETIME(),
        ExpiresAt   DATETIME2        NOT NULL,
        RevokedAt   DATETIME2        NULL,
        CONSTRAINT FK_CtSessions_Device FOREIGN KEY (DeviceId) REFERENCES dbo.CtDevices (DeviceId),
        CONSTRAINT FK_CtSessions_Person FOREIGN KEY (PersonId) REFERENCES dbo.CtPeople (PersonId)
    );
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_CtSessions_Token' AND object_id = OBJECT_ID('dbo.CtSessions'))
    CREATE UNIQUE INDEX UX_CtSessions_Token ON dbo.CtSessions (TokenHash);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_CtSessions_Device' AND object_id = OBJECT_ID('dbo.CtSessions'))
    CREATE INDEX IX_CtSessions_Device ON dbo.CtSessions (DeviceId);

IF OBJECT_ID('dbo.CtStudies', 'U') IS NULL
    CREATE TABLE dbo.CtStudies (
        StudyId    UNIQUEIDENTIFIER NOT NULL CONSTRAINT PK_CtStudies PRIMARY KEY CONSTRAINT DF_CtStudies_Id DEFAULT NEWID(),
        Name       NVARCHAR(100)    NOT NULL,
        Rate       DECIMAL(12,2)    NOT NULL CONSTRAINT DF_CtStudies_Rate DEFAULT 0,
        IsActive   BIT              NOT NULL CONSTRAINT DF_CtStudies_IsActive DEFAULT 1,
        CreatedAt  DATETIME2        NOT NULL CONSTRAINT DF_CtStudies_CreatedAt DEFAULT SYSUTCDATETIME(),
        CONSTRAINT CK_CtStudies_Rate CHECK (Rate >= 0)
    );
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_CtStudies_Name' AND object_id = OBJECT_ID('dbo.CtStudies'))
    CREATE UNIQUE INDEX UX_CtStudies_Name ON dbo.CtStudies (Name);

IF OBJECT_ID('dbo.CtRevenueEntries', 'U') IS NULL
    CREATE TABLE dbo.CtRevenueEntries (
        EntryId            UNIQUEIDENTIFIER NOT NULL CONSTRAINT PK_CtRevenueEntries PRIMARY KEY,
        EntryDate          DATE             NOT NULL,
        PatientName        NVARCHAR(150)    NOT NULL,
        Age                INT              NULL,
        Gender             NVARCHAR(1)      NULL,      -- M | F | O
        Study              NVARCHAR(100)    NULL,
        History            NVARCHAR(300)    NULL,
        ReferredBy         NVARCHAR(150)    NULL,
        FilmDelivered      BIT              NOT NULL CONSTRAINT DF_CtRevenue_Film DEFAULT 1,
        Amount             DECIMAL(12,2)    NOT NULL CONSTRAINT DF_CtRevenue_Amount DEFAULT 0,
        LessAmount         DECIMAL(12,2)    NOT NULL CONSTRAINT DF_CtRevenue_Less DEFAULT 0,
        Incentive          DECIMAL(12,2)    NOT NULL CONSTRAINT DF_CtRevenue_Incentive DEFAULT 0,
        PaymentMode        NVARCHAR(10)     NULL,      -- CASH | UPI | CARD
        CreatedAt          DATETIME2        NOT NULL CONSTRAINT DF_CtRevenue_CreatedAt DEFAULT SYSUTCDATETIME(),
        CreatedByPersonId  UNIQUEIDENTIFIER NULL,
        CreatedByName      NVARCHAR(100)    NULL,
        CreatedDeviceId    UNIQUEIDENTIFIER NULL,
        UpdatedAt          DATETIME2        NULL,
        UpdatedByName      NVARCHAR(100)    NULL,
        IsDeleted          BIT              NOT NULL CONSTRAINT DF_CtRevenue_IsDeleted DEFAULT 0,
        DeletedAt          DATETIME2        NULL,
        DeletedByName      NVARCHAR(100)    NULL,
        RowVersion         ROWVERSION       NOT NULL,
        CONSTRAINT CK_CtRevenue_Age CHECK (Age IS NULL OR (Age >= 0 AND Age <= 130)),
        CONSTRAINT CK_CtRevenue_Gender CHECK (Gender IS NULL OR Gender IN (N'M', N'F', N'O')),
        CONSTRAINT CK_CtRevenue_Money CHECK (Amount >= 0 AND LessAmount >= 0 AND Incentive >= 0),
        CONSTRAINT CK_CtRevenue_Mode CHECK (PaymentMode IS NULL OR PaymentMode IN (N'CASH', N'UPI', N'CARD'))
    );
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_CtRevenue_Date' AND object_id = OBJECT_ID('dbo.CtRevenueEntries'))
    CREATE INDEX IX_CtRevenue_Date ON dbo.CtRevenueEntries (EntryDate, IsDeleted)
        INCLUDE (Amount, LessAmount, Incentive, Study, ReferredBy, FilmDelivered);

IF OBJECT_ID('dbo.CtConstantCosts', 'U') IS NULL
    CREATE TABLE dbo.CtConstantCosts (
        ConstantCostId  UNIQUEIDENTIFIER NOT NULL CONSTRAINT PK_CtConstantCosts PRIMARY KEY,
        SeriesId        UNIQUEIDENTIFIER NOT NULL,
        Name            NVARCHAR(150)    NOT NULL,
        Category        NVARCHAR(80)     NULL,
        MonthlyAmount   DECIMAL(12,2)    NOT NULL,
        DueDay          TINYINT          NULL,
        FromMonth       DATE             NOT NULL,   -- first day of the first month it counts
        ToMonth         DATE             NULL,       -- first day of the last month it counts; NULL = still running
        CreatedAt       DATETIME2        NOT NULL CONSTRAINT DF_CtConstant_CreatedAt DEFAULT SYSUTCDATETIME(),
        CreatedByName   NVARCHAR(100)    NULL,
        UpdatedAt       DATETIME2        NULL,
        UpdatedByName   NVARCHAR(100)    NULL,
        IsDeleted       BIT              NOT NULL CONSTRAINT DF_CtConstant_IsDeleted DEFAULT 0,
        RowVersion      ROWVERSION       NOT NULL,
        CONSTRAINT CK_CtConstant_Amount CHECK (MonthlyAmount >= 0),
        CONSTRAINT CK_CtConstant_DueDay CHECK (DueDay IS NULL OR (DueDay >= 1 AND DueDay <= 31)),
        CONSTRAINT CK_CtConstant_Months CHECK (ToMonth IS NULL OR ToMonth >= FromMonth)
    );
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_CtConstant_Months' AND object_id = OBJECT_ID('dbo.CtConstantCosts'))
    CREATE INDEX IX_CtConstant_Months ON dbo.CtConstantCosts (FromMonth, ToMonth) WHERE IsDeleted = 0;

IF OBJECT_ID('dbo.CtExpenses', 'U') IS NULL
    CREATE TABLE dbo.CtExpenses (
        ExpenseId          UNIQUEIDENTIFIER NOT NULL CONSTRAINT PK_CtExpenses PRIMARY KEY,
        ExpenseDate        DATE             NOT NULL,
        Item               NVARCHAR(150)    NOT NULL,
        Category           NVARCHAR(80)     NULL,
        CostType           NVARCHAR(10)     NOT NULL CONSTRAINT DF_CtExpenses_CostType DEFAULT N'VARIABLE',
        PaidTo             NVARCHAR(150)    NULL,
        PaymentMode        NVARCHAR(10)     NULL,      -- CASH | UPI | CARD | BANK
        Amount             DECIMAL(12,2)    NOT NULL,
        Note               NVARCHAR(300)    NULL,
        ConstantCostId     UNIQUEIDENTIFIER NULL,      -- set when this pays a monthly cost
        ForMonth           DATE             NULL,      -- the month that payment is for
        CreatedAt          DATETIME2        NOT NULL CONSTRAINT DF_CtExpenses_CreatedAt DEFAULT SYSUTCDATETIME(),
        CreatedByPersonId  UNIQUEIDENTIFIER NULL,
        CreatedByName      NVARCHAR(100)    NULL,
        CreatedDeviceId    UNIQUEIDENTIFIER NULL,
        UpdatedAt          DATETIME2        NULL,
        UpdatedByName      NVARCHAR(100)    NULL,
        IsDeleted          BIT              NOT NULL CONSTRAINT DF_CtExpenses_IsDeleted DEFAULT 0,
        DeletedAt          DATETIME2        NULL,
        DeletedByName      NVARCHAR(100)    NULL,
        RowVersion         ROWVERSION       NOT NULL,
        CONSTRAINT FK_CtExpenses_Constant FOREIGN KEY (ConstantCostId) REFERENCES dbo.CtConstantCosts (ConstantCostId),
        CONSTRAINT CK_CtExpenses_CostType CHECK (CostType IN (N'VARIABLE', N'CONSTANT')),
        CONSTRAINT CK_CtExpenses_Mode CHECK (PaymentMode IS NULL OR PaymentMode IN (N'CASH', N'UPI', N'CARD', N'BANK')),
        CONSTRAINT CK_CtExpenses_Amount CHECK (Amount >= 0),
        CONSTRAINT CK_CtExpenses_Link CHECK ((ConstantCostId IS NULL AND ForMonth IS NULL) OR (ConstantCostId IS NOT NULL AND ForMonth IS NOT NULL AND CostType = N'CONSTANT'))
    );
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_CtExpenses_Date' AND object_id = OBJECT_ID('dbo.CtExpenses'))
    CREATE INDEX IX_CtExpenses_Date ON dbo.CtExpenses (ExpenseDate, IsDeleted) INCLUDE (Amount, CostType, Category, ConstantCostId);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_CtExpenses_ConstantMonth' AND object_id = OBJECT_ID('dbo.CtExpenses'))
    CREATE UNIQUE INDEX UX_CtExpenses_ConstantMonth ON dbo.CtExpenses (ConstantCostId, ForMonth)
        WHERE IsDeleted = 0 AND ConstantCostId IS NOT NULL;

IF OBJECT_ID('dbo.CtActivityLog', 'U') IS NULL
    CREATE TABLE dbo.CtActivityLog (
        LogId        BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_CtActivityLog PRIMARY KEY,
        At           DATETIME2        NOT NULL CONSTRAINT DF_CtActivity_At DEFAULT SYSUTCDATETIME(),
        PersonId     UNIQUEIDENTIFIER NULL,
        PersonName   NVARCHAR(100)    NULL,
        DeviceId     UNIQUEIDENTIFIER NULL,
        DeviceName   NVARCHAR(100)    NULL,
        Action       NVARCHAR(20)     NOT NULL,   -- ADD | EDIT | DELETE | RESTORE | SIGN_IN | NEW_DEVICE | SWITCH | BLOCK | UNBLOCK | PAY | SETTINGS
        EntityType   NVARCHAR(20)     NOT NULL,   -- REVENUE | EXPENSE | CONSTANT | STUDY | DEVICE | PERSON | SETTINGS
        EntityId     NVARCHAR(50)     NULL,
        ForDate      DATE             NULL,       -- the day sheet the change belongs to
        Summary      NVARCHAR(400)    NOT NULL,
        ChangesJson  NVARCHAR(MAX)    NULL        -- {"Less":{"from":"₹0","to":"₹500"}}
    );
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_CtActivity_At' AND object_id = OBJECT_ID('dbo.CtActivityLog'))
    CREATE INDEX IX_CtActivity_At ON dbo.CtActivityLog (At DESC);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_CtActivity_Entity' AND object_id = OBJECT_ID('dbo.CtActivityLog'))
    CREATE INDEX IX_CtActivity_Entity ON dbo.CtActivityLog (EntityType, EntityId);
GO

-- The activity log can only grow: nobody, the API included, may change or remove a line.
CREATE OR ALTER TRIGGER dbo.TR_CtActivityLog_AppendOnly
ON dbo.CtActivityLog
INSTEAD OF UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    THROW 51022, N'CtActivityLog is append-only: lines cannot be changed or deleted.', 1;
END;
GO

-- A few common studies to start with; rates are left at 0 for the centre to fill in.
IF NOT EXISTS (SELECT 1 FROM dbo.CtStudies)
    INSERT INTO dbo.CtStudies (Name, Rate) VALUES
        (N'NCCT Head', 0), (N'CECT Head', 0), (N'NCCT Chest', 0), (N'CECT Chest', 0), (N'HRCT Chest', 0),
        (N'NCCT Abdomen', 0), (N'CECT Abdomen', 0), (N'NCCT KUB', 0), (N'HRCT Temporal', 0), (N'CT PNS', 0);
GO
