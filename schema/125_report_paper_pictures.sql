-- ============================================================
-- 125 REPORT PAPER — pictures on or off, and how many across
-- Mirrors PrescriptionProtocol (1Rad.Domain/Entities/PrescriptionProtocol.cs).
--
-- A centre chooses, with its other report paper settings, whether the pictures
-- kept for a report (schema 124) print in it, and whether they print two or
-- three across.
--
--  ShowReportPictures    1 = print the Pictures block (default).
--  ReportPicturesAcross  2 (default) or 3.
--
-- Requires 111. Safe to run more than once.
-- Rollback: rollback/125_rollback_report_paper_pictures.sql
-- ============================================================
SET NOCOUNT ON;

IF OBJECT_ID('dbo.PrescriptionProtocols', 'U') IS NULL
    THROW 51250, 'dbo.PrescriptionProtocols is missing. Run the earlier scripts first.', 1;

IF COL_LENGTH('dbo.PrescriptionProtocols', 'ShowReportPictures') IS NULL
    ALTER TABLE [dbo].[PrescriptionProtocols] ADD [ShowReportPictures] BIT NOT NULL
        CONSTRAINT [DF_PrescriptionProtocols_ShowReportPictures] DEFAULT (1);
IF COL_LENGTH('dbo.PrescriptionProtocols', 'ReportPicturesAcross') IS NULL
    ALTER TABLE [dbo].[PrescriptionProtocols] ADD [ReportPicturesAcross] INT NOT NULL
        CONSTRAINT [DF_PrescriptionProtocols_ReportPicturesAcross] DEFAULT (2);

PRINT 'Applied 125';
