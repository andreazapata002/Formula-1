-- Formula 1 (2006+) LapTimes Table Schema
-- Execute directly against the target Azure SQL database after 01_create_tables.sql and 02_insert_data.sql.

DROP TABLE IF EXISTS dbo.[LapTimes];
GO

CREATE TABLE dbo.[LapTimes] (
    [raceId] INT NOT NULL,
    [driverId] INT NOT NULL,
    [lap] INT NOT NULL,
    [position] INT NOT NULL,
    [time] VARCHAR(20) NOT NULL,
    [milliseconds] BIGINT NOT NULL,
    CONSTRAINT [PK_LapTimes] PRIMARY KEY ([raceId], [driverId], [lap]),
    CONSTRAINT [FK_LapTimes_raceId] FOREIGN KEY ([raceId]) REFERENCES dbo.[races] ([raceId]),
    CONSTRAINT [FK_LapTimes_driverId] FOREIGN KEY ([driverId]) REFERENCES dbo.[drivers] ([driverId])
);
GO
