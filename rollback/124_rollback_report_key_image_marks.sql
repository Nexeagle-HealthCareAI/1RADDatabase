-- Rollback for 124_report_key_image_marks.sql. Roll the API back FIRST.
-- Removes the marks, brightness, part, print switch and order of kept pictures.
-- The kept pictures themselves (and their captions) stay.
SET NOCOUNT ON;
IF OBJECT_ID('dbo.DF_ReportKeyImages_InReport', 'D') IS NOT NULL ALTER TABLE dbo.ReportKeyImages DROP CONSTRAINT DF_ReportKeyImages_InReport;
IF OBJECT_ID('dbo.DF_ReportKeyImages_SortOrder', 'D') IS NOT NULL ALTER TABLE dbo.ReportKeyImages DROP CONSTRAINT DF_ReportKeyImages_SortOrder;
IF COL_LENGTH('dbo.ReportKeyImages', 'MarksJson') IS NOT NULL ALTER TABLE dbo.ReportKeyImages DROP COLUMN MarksJson;
IF COL_LENGTH('dbo.ReportKeyImages', 'WindowCenter') IS NOT NULL ALTER TABLE dbo.ReportKeyImages DROP COLUMN WindowCenter;
IF COL_LENGTH('dbo.ReportKeyImages', 'WindowWidth') IS NOT NULL ALTER TABLE dbo.ReportKeyImages DROP COLUMN WindowWidth;
IF COL_LENGTH('dbo.ReportKeyImages', 'PartKey') IS NOT NULL ALTER TABLE dbo.ReportKeyImages DROP COLUMN PartKey;
IF COL_LENGTH('dbo.ReportKeyImages', 'InReport') IS NOT NULL ALTER TABLE dbo.ReportKeyImages DROP COLUMN InReport;
IF COL_LENGTH('dbo.ReportKeyImages', 'SortOrder') IS NOT NULL ALTER TABLE dbo.ReportKeyImages DROP COLUMN SortOrder;
PRINT 'Rolled back 124';
