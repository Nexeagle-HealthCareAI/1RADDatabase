-- ============================================================
-- Migration 123 - StudyShares: stored share links for an imaging study
--
-- One row per link. A link can be listed, stopped, protected with a 4-digit
-- code, and it records when it was opened. Only a SHA-256 hash of the link's
-- secret is kept (TokenHash), so the link cannot be read back from here.
--
-- Purpose: REFERRER (report with pictures to the doctor who sent the patient),
--          ANYONE   (view only: patient, family, any doctor),
--          OUTSIDE  (an outside doctor writes and signs the report through the link;
--                    CompletedAt and ReportId are set when they sign, and the
--                    link is read-only from then on).
-- ExpiresAt NULL means "until stopped". The older stateless 24-hour links keep
-- working and are not stored here.
-- ============================================================
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

IF OBJECT_ID('dbo.StudyShares', 'U') IS NULL
BEGIN
    CREATE TABLE [dbo].[StudyShares] (
        [Id]              UNIQUEIDENTIFIER NOT NULL CONSTRAINT [DF_StudyShares_Id] DEFAULT (NEWID()),
        [HospitalId]      UNIQUEIDENTIFIER NOT NULL,
        [ImagingStudyId]  UNIQUEIDENTIFIER NOT NULL,
        [TokenHash]       CHAR(64)         NOT NULL,
        [Purpose]         NVARCHAR(20)     NOT NULL CONSTRAINT [DF_StudyShares_Purpose] DEFAULT (N'ANYONE'),
        [RecipientName]   NVARCHAR(120)    NULL,
        [RecipientMobile] NVARCHAR(20)     NULL,
        [IncludeReport]   BIT              NOT NULL CONSTRAINT [DF_StudyShares_IncludeReport] DEFAULT (1),
        [IncludePictures] BIT              NOT NULL CONSTRAINT [DF_StudyShares_IncludePictures] DEFAULT (1),
        [IncludeHistory]  BIT              NOT NULL CONSTRAINT [DF_StudyShares_IncludeHistory] DEFAULT (0),
        [PinHash]         CHAR(64)         NULL,
        [FailedPinCount]  INT              NOT NULL CONSTRAINT [DF_StudyShares_FailedPin] DEFAULT (0),
        [ExpiresAt]       DATETIME2        NULL,
        [RevokedAt]       DATETIME2        NULL,
        [CreatedByUserId] UNIQUEIDENTIFIER NULL,
        [CreatedAt]       DATETIME2        NOT NULL CONSTRAINT [DF_StudyShares_CreatedAt] DEFAULT (SYSUTCDATETIME()),
        [FirstOpenedAt]   DATETIME2        NULL,
        [LastOpenedAt]    DATETIME2        NULL,
        [OpenCount]       INT              NOT NULL CONSTRAINT [DF_StudyShares_OpenCount] DEFAULT (0),
        [CompletedAt]     DATETIME2        NULL,
        [ReportId]        UNIQUEIDENTIFIER NULL,
        CONSTRAINT [PK_StudyShares] PRIMARY KEY CLUSTERED ([Id])
    );
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_StudyShares_TokenHash' AND object_id = OBJECT_ID('dbo.StudyShares'))
    CREATE UNIQUE INDEX [UX_StudyShares_TokenHash] ON [dbo].[StudyShares] ([TokenHash]);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_StudyShares_Hospital_Study' AND object_id = OBJECT_ID('dbo.StudyShares'))
    CREATE INDEX [IX_StudyShares_Hospital_Study] ON [dbo].[StudyShares] ([HospitalId], [ImagingStudyId]) INCLUDE ([RevokedAt], [ExpiresAt]);
GO
