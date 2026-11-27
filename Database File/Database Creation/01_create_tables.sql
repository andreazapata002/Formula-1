-- Formula 1 (2006+) Azure SQL Database Schema
-- Execute directly against the target empty Azure SQL database.

DROP TABLE IF EXISTS dbo.[sprint_results];
DROP TABLE IF EXISTS dbo.[constructor_results];
DROP TABLE IF EXISTS dbo.[constructor_standings];
DROP TABLE IF EXISTS dbo.[driver_standings];
DROP TABLE IF EXISTS dbo.[pit_stops];
DROP TABLE IF EXISTS dbo.[qualifying];
DROP TABLE IF EXISTS dbo.[results];
DROP TABLE IF EXISTS dbo.[races];
DROP TABLE IF EXISTS dbo.[status];
DROP TABLE IF EXISTS dbo.[constructors];
DROP TABLE IF EXISTS dbo.[drivers];
DROP TABLE IF EXISTS dbo.[circuits];
DROP TABLE IF EXISTS dbo.[seasons];
GO

CREATE TABLE dbo.[seasons] (
    [year] INT NOT NULL,
    [url] VARCHAR(100) NOT NULL,
    CONSTRAINT [PK_seasons] PRIMARY KEY ([year])
);
GO

CREATE TABLE dbo.[circuits] (
    [circuitId] INT NOT NULL,
    [circuitRef] VARCHAR(50) NOT NULL,
    [name] VARCHAR(100) NOT NULL,
    [location] VARCHAR(50) NOT NULL,
    [country] VARCHAR(50) NOT NULL,
    [lat] DECIMAL(9, 6) NULL,
    [lng] DECIMAL(9, 6) NULL,
    [alt] INT NULL,
    [url] VARCHAR(150) NOT NULL,
    CONSTRAINT [PK_circuits] PRIMARY KEY ([circuitId])
);
GO

CREATE TABLE dbo.[drivers] (
    [driverId] INT NOT NULL,
    [driverRef] VARCHAR(50) NOT NULL,
    [number] INT NULL,
    [code] VARCHAR(5) NULL,
    [forename] VARCHAR(50) NOT NULL,
    [surname] VARCHAR(50) NOT NULL,
    [dob] DATE NOT NULL,
    [nationality] VARCHAR(50) NOT NULL,
    [url] VARCHAR(150) NOT NULL,
    CONSTRAINT [PK_drivers] PRIMARY KEY ([driverId])
);
GO

CREATE TABLE dbo.[constructors] (
    [constructorId] INT NOT NULL,
    [constructorRef] VARCHAR(50) NOT NULL,
    [name] VARCHAR(50) NOT NULL,
    [nationality] VARCHAR(50) NOT NULL,
    [url] VARCHAR(150) NOT NULL,
    CONSTRAINT [PK_constructors] PRIMARY KEY ([constructorId])
);
GO

CREATE TABLE dbo.[status] (
    [statusId] INT NOT NULL,
    [status] VARCHAR(50) NOT NULL,
    CONSTRAINT [PK_status] PRIMARY KEY ([statusId])
);
GO

CREATE TABLE dbo.[races] (
    [raceId] INT NOT NULL,
    [year] INT NOT NULL,
    [round] INT NOT NULL,
    [circuitId] INT NOT NULL,
    [name] VARCHAR(100) NOT NULL,
    [date] DATE NOT NULL,
    [time] TIME(0) NULL,
    [url] VARCHAR(150) NOT NULL,
    [fp1_date] DATE NULL,
    [fp1_time] TIME(0) NULL,
    [fp2_date] DATE NULL,
    [fp2_time] TIME(0) NULL,
    [fp3_date] DATE NULL,
    [fp3_time] TIME(0) NULL,
    [quali_date] DATE NULL,
    [quali_time] TIME(0) NULL,
    [sprint_date] DATE NULL,
    [sprint_time] TIME(0) NULL,
    CONSTRAINT [PK_races] PRIMARY KEY ([raceId]),
    CONSTRAINT [FK_races_year] FOREIGN KEY ([year]) REFERENCES dbo.[seasons] ([year]),
    CONSTRAINT [FK_races_circuitId] FOREIGN KEY ([circuitId]) REFERENCES dbo.[circuits] ([circuitId])
);
GO

CREATE TABLE dbo.[results] (
    [resultId] INT NOT NULL,
    [raceId] INT NOT NULL,
    [driverId] INT NOT NULL,
    [constructorId] INT NOT NULL,
    [number] INT NULL,
    [grid] INT NULL,
    [position] INT NULL,
    [positionText] VARCHAR(10) NOT NULL,
    [positionOrder] INT NOT NULL,
    [points] DECIMAL(6, 2) NOT NULL,
    [laps] INT NOT NULL,
    [time] VARCHAR(20) NULL,
    [milliseconds] BIGINT NULL,
    [fastestLap] INT NULL,
    [rank] INT NULL,
    [fastestLapTime] VARCHAR(20) NULL,
    [fastestLapSpeed] DECIMAL(7, 3) NULL,
    [statusId] INT NOT NULL,
    CONSTRAINT [PK_results] PRIMARY KEY ([resultId]),
    CONSTRAINT [FK_results_raceId] FOREIGN KEY ([raceId]) REFERENCES dbo.[races] ([raceId]),
    CONSTRAINT [FK_results_driverId] FOREIGN KEY ([driverId]) REFERENCES dbo.[drivers] ([driverId]),
    CONSTRAINT [FK_results_constructorId] FOREIGN KEY ([constructorId]) REFERENCES dbo.[constructors] ([constructorId]),
    CONSTRAINT [FK_results_statusId] FOREIGN KEY ([statusId]) REFERENCES dbo.[status] ([statusId])
);
GO

CREATE TABLE dbo.[qualifying] (
    [qualifyId] INT NOT NULL,
    [raceId] INT NOT NULL,
    [driverId] INT NOT NULL,
    [constructorId] INT NOT NULL,
    [number] INT NOT NULL,
    [position] INT NOT NULL,
    [q1] VARCHAR(15) NULL,
    [q2] VARCHAR(15) NULL,
    [q3] VARCHAR(15) NULL,
    CONSTRAINT [PK_qualifying] PRIMARY KEY ([qualifyId]),
    CONSTRAINT [FK_qualifying_raceId] FOREIGN KEY ([raceId]) REFERENCES dbo.[races] ([raceId]),
    CONSTRAINT [FK_qualifying_driverId] FOREIGN KEY ([driverId]) REFERENCES dbo.[drivers] ([driverId]),
    CONSTRAINT [FK_qualifying_constructorId] FOREIGN KEY ([constructorId]) REFERENCES dbo.[constructors] ([constructorId])
);
GO

CREATE TABLE dbo.[pit_stops] (
    [raceId] INT NOT NULL,
    [driverId] INT NOT NULL,
    [stop] INT NOT NULL,
    [lap] INT NOT NULL,
    [time] TIME(0) NOT NULL,
    [duration] VARCHAR(15) NULL,
    [milliseconds] BIGINT NULL,
    CONSTRAINT [PK_pit_stops] PRIMARY KEY ([raceId], [driverId], [stop]),
    CONSTRAINT [FK_pit_stops_raceId] FOREIGN KEY ([raceId]) REFERENCES dbo.[races] ([raceId]),
    CONSTRAINT [FK_pit_stops_driverId] FOREIGN KEY ([driverId]) REFERENCES dbo.[drivers] ([driverId])
);
GO

CREATE TABLE dbo.[driver_standings] (
    [driverStandingsId] INT NOT NULL,
    [raceId] INT NOT NULL,
    [driverId] INT NOT NULL,
    [points] DECIMAL(6, 2) NOT NULL,
    [position] INT NULL,
    [positionText] VARCHAR(10) NOT NULL,
    [wins] INT NOT NULL,
    CONSTRAINT [PK_driver_standings] PRIMARY KEY ([driverStandingsId]),
    CONSTRAINT [FK_driver_standings_raceId] FOREIGN KEY ([raceId]) REFERENCES dbo.[races] ([raceId]),
    CONSTRAINT [FK_driver_standings_driverId] FOREIGN KEY ([driverId]) REFERENCES dbo.[drivers] ([driverId])
);
GO

CREATE TABLE dbo.[constructor_standings] (
    [constructorStandingsId] INT NOT NULL,
    [raceId] INT NOT NULL,
    [constructorId] INT NOT NULL,
    [points] DECIMAL(6, 2) NOT NULL,
    [position] INT NOT NULL,
    [positionText] VARCHAR(10) NOT NULL,
    [wins] INT NOT NULL,
    CONSTRAINT [PK_constructor_standings] PRIMARY KEY ([constructorStandingsId]),
    CONSTRAINT [FK_constructor_standings_raceId] FOREIGN KEY ([raceId]) REFERENCES dbo.[races] ([raceId]),
    CONSTRAINT [FK_constructor_standings_constructorId] FOREIGN KEY ([constructorId]) REFERENCES dbo.[constructors] ([constructorId])
);
GO

CREATE TABLE dbo.[constructor_results] (
    [constructorResultsId] INT NOT NULL,
    [raceId] INT NOT NULL,
    [constructorId] INT NOT NULL,
    [points] DECIMAL(6, 2) NOT NULL,
    [status] VARCHAR(5) NULL,
    CONSTRAINT [PK_constructor_results] PRIMARY KEY ([constructorResultsId]),
    CONSTRAINT [FK_constructor_results_raceId] FOREIGN KEY ([raceId]) REFERENCES dbo.[races] ([raceId]),
    CONSTRAINT [FK_constructor_results_constructorId] FOREIGN KEY ([constructorId]) REFERENCES dbo.[constructors] ([constructorId])
);
GO

CREATE TABLE dbo.[sprint_results] (
    [resultId] INT NOT NULL,
    [raceId] INT NOT NULL,
    [driverId] INT NOT NULL,
    [constructorId] INT NOT NULL,
    [number] INT NULL,
    [grid] INT NULL,
    [position] INT NULL,
    [positionText] VARCHAR(10) NOT NULL,
    [positionOrder] INT NOT NULL,
    [points] DECIMAL(6, 2) NOT NULL,
    [laps] INT NOT NULL,
    [time] VARCHAR(20) NULL,
    [milliseconds] BIGINT NULL,
    [fastestLap] INT NULL,
    [fastestLapTime] VARCHAR(20) NULL,
    [statusId] INT NULL,
    [rank] INT NULL,
    CONSTRAINT [PK_sprint_results] PRIMARY KEY ([resultId]),
    CONSTRAINT [FK_sprint_results_raceId] FOREIGN KEY ([raceId]) REFERENCES dbo.[races] ([raceId]),
    CONSTRAINT [FK_sprint_results_driverId] FOREIGN KEY ([driverId]) REFERENCES dbo.[drivers] ([driverId]),
    CONSTRAINT [FK_sprint_results_constructorId] FOREIGN KEY ([constructorId]) REFERENCES dbo.[constructors] ([constructorId]),
    CONSTRAINT [FK_sprint_results_statusId] FOREIGN KEY ([statusId]) REFERENCES dbo.[status] ([statusId])
);
GO
