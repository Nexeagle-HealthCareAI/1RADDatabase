-- Rollback for 125_report_paper_pictures.sql. Roll the API back FIRST.
-- Removes the two report paper settings for pictures. Kept pictures are not touched.
SET NOCOUNT ON;
IF OBJECT_ID('dbo.DF_PrescriptionProtocols_ShowReportPictures', 'D') IS NOT NULL ALTER TABLE dbo.PrescriptionProtocols DROP CONSTRAINT DF_PrescriptionProtocols_ShowReportPictures;
IF OBJECT_ID('dbo.DF_PrescriptionProtocols_ReportPicturesAcross', 'D') IS NOT NULL ALTER TABLE dbo.PrescriptionProtocols DROP CONSTRAINT DF_PrescriptionProtocols_ReportPicturesAcross;
IF COL_LENGTH('dbo.PrescriptionProtocols', 'ShowReportPictures') IS NOT NULL ALTER TABLE dbo.PrescriptionProtocols DROP COLUMN ShowReportPictures;
IF COL_LENGTH('dbo.PrescriptionProtocols', 'ReportPicturesAcross') IS NOT NULL ALTER TABLE dbo.PrescriptionProtocols DROP COLUMN ReportPicturesAcross;
PRINT 'Rolled back 125';
