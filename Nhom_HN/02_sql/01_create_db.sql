-- ============================================================================
-- 01_create_db.sql
-- Tao CSDL PJICO_DWH va 3 schema: core, etl, mart
-- ============================================================================
IF DB_ID(N'PJICO_DWH') IS NULL
BEGIN
    CREATE DATABASE [PJICO_DWH];
END;
GO

USE [PJICO_DWH];
GO

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'core')
    EXEC(N'CREATE SCHEMA [core]');
GO

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'etl')
    EXEC(N'CREATE SCHEMA [etl]');
GO

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'mart')
    EXEC(N'CREATE SCHEMA [mart]');
GO
