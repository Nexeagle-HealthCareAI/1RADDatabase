-- ============================================================
-- 124 PICTURES IN THE REPORT — marks, caption order and print switch
-- Mirrors ReportKeyImage (1Rad.Domain/Entities/ReportImageLinks.cs).
--
-- A picture the doctor kept in the viewer (dbo.ReportKeyImages, schema 115)
-- can now be printed in the report with the finding marked on it.
--
--  MarksJson     the arrows, circles and measured lines drawn on the picture,
--                as positions from 0 to 1 across and down, so they stay in
--                place at any size. The picture itself is never altered.
--  WindowCenter  the brightness the doctor chose when keeping the picture,
--  WindowWidth   so it prints the way it was seen (NULL = the picture's own).
--  PartKey       the part of the report the picture belongs to (e.g. "liver").
--  InReport      1 = print this picture in the report. Default 0, so pictures
--                kept before this script never appear in reports already signed.
--  SortOrder     print order within the report.
--
-- The existing Note column is the caption.
--
-- Requires 115. Safe to run more than once.
-- Rollback: rollback/124_rollback_report_key_image_marks.sql
-- ============================================================
SET NOCOUNT ON;

IF OBJECT_ID('dbo.ReportKeyImages', 'U') IS NULL
    THROW 51240, 'Run 115_report_image_links.sql first.', 1;

IF COL_LENGTH('dbo.ReportKeyImages', 'MarksJson') IS NULL
    ALTER TABLE dbo.ReportKeyImages ADD MarksJson NVARCHAR(MAX) NULL;
IF COL_LENGTH('dbo.ReportKeyImages', 'WindowCenter') IS NULL
    ALTER TABLE dbo.ReportKeyImages ADD WindowCenter FLOAT NULL;
IF COL_LENGTH('dbo.ReportKeyImages', 'WindowWidth') IS NULL
    ALTER TABLE dbo.ReportKeyImages ADD WindowWidth FLOAT NULL;
IF COL_LENGTH('dbo.ReportKeyImages', 'PartKey') IS NULL
    ALTER TABLE dbo.ReportKeyImages ADD PartKey NVARCHAR(80) NULL;
IF COL_LENGTH('dbo.ReportKeyImages', 'InReport') IS NULL
    ALTER TABLE dbo.ReportKeyImages ADD InReport BIT NOT NULL
        CONSTRAINT DF_ReportKeyImages_InReport DEFAULT 0;
IF COL_LENGTH('dbo.ReportKeyImages', 'SortOrder') IS NULL
    ALTER TABLE dbo.ReportKeyImages ADD SortOrder INT NOT NULL
        CONSTRAINT DF_ReportKeyImages_SortOrder DEFAULT 0;

PRINT 'Applied 124';
