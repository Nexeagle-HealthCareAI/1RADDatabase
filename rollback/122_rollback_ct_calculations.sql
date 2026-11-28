-- Rollback for 122_ct_calculations.sql. Roll the API back FIRST.
-- Removes every CT Calculations table and ALL of its data (patients, expenses,
-- monthly costs, people, devices and the activity log). Take a backup first.
SET NOCOUNT ON;
IF OBJECT_ID('dbo.TR_CtActivityLog_AppendOnly', 'TR') IS NOT NULL DROP TRIGGER dbo.TR_CtActivityLog_AppendOnly;
IF OBJECT_ID('dbo.CtActivityLog', 'U') IS NOT NULL DROP TABLE dbo.CtActivityLog;
IF OBJECT_ID('dbo.CtExpenses', 'U') IS NOT NULL DROP TABLE dbo.CtExpenses;
IF OBJECT_ID('dbo.CtConstantCosts', 'U') IS NOT NULL DROP TABLE dbo.CtConstantCosts;
IF OBJECT_ID('dbo.CtRevenueEntries', 'U') IS NOT NULL DROP TABLE dbo.CtRevenueEntries;
IF OBJECT_ID('dbo.CtStudies', 'U') IS NOT NULL DROP TABLE dbo.CtStudies;
IF OBJECT_ID('dbo.CtSessions', 'U') IS NOT NULL DROP TABLE dbo.CtSessions;
IF OBJECT_ID('dbo.CtDevices', 'U') IS NOT NULL DROP TABLE dbo.CtDevices;
IF OBJECT_ID('dbo.CtPeople', 'U') IS NOT NULL DROP TABLE dbo.CtPeople;
IF OBJECT_ID('dbo.CtSettings', 'U') IS NOT NULL DROP TABLE dbo.CtSettings;
PRINT 'Rolled back 122';
