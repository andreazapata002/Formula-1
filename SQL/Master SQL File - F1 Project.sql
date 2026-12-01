-- This Dataset is filtered from the 2006 Bahrain GP up to the 2026 Abu Dhabi GP.
-- At the time the dataset was downloaded and transformed, the latest race with results was the Las Vegas GP (Nov 22nd 2026)
-- The Qatar and Abu Dhabi GP are in the dataset, but they haven't happened as of 11/26/26.

--------------------------------------------------------------------------------------------------------------------------

--  The queries below were originally exploratory queries to ensure the data was solid after the transformation script. 
--  They were improved to have additional information and techniques beyond a basic select.
--  They were turned into stored procedures that can be narrowed down by year:

-- #1 Get all drivers and their stats by year, and/or code.

EXEC usp_GetDrivers @year = NULL, @drivercode = NULL -- -> leave NULL for all, pass a year (between 2006 and 2026) and/or pass driver code (IE: HAM, VER, FIS, WEB) 

-- #2 Get all teams with their cumulative points and wins.

EXEC usp_GetTeams @year = NULL -- -> leave NULL for all or pass a year (between 2006 and 2026)

-- #3 Get all race information and podium scorers

EXEC usp_GetRaces NULL -- -> leave NULL for all or pass a year (between 2006 and 2026)

--------------------------------------------------------------------------------------------------------------------------

-- #### Procedures using the vRegulationEras view ####

-- They should be run with from eras 1 through 4.
-- The reason it was designed like that is that the amount of points awarded per win is not the same through eras. 
-- Although the difference may not be huge, leaving eras by themselves is a good way to compare apples to apples.

-- #4 Era view creation -> It can be found in its own category below.

-- #5 Which drivers dominated accross the regulation changes? 

EXEC usp_GetDriverEraPoints 4

-- #6 By percentage of points, which teams were dominant in the constructor championships accross the eras?

EXEC usp_GetConstructorEraDominance 3

-- #7 Which drivers were dominant in the driver championships accross the eras?

EXEC usp_GetDriverEraDominance 2

--------------------------------------------------------------------------------------------------------------------------

-- #### Procedure using the #CountryMapping temp table ####

-- #8 Was just a query checking how many nationalities are in the dataset to map them in a temp table -> It can be found in its own category below.

-- #9 is a query creating a temp table mapping the nationalities from #8 to their countries, to enable grouping by countries. -> It can be found in its own category below.

-- #10 Which countries have the most point producing drivers in the motorsport, and how do their top performers contribute to the overall score of for the country? 

EXEC usp_GetCountryDrivers

-- #11 Is the home race curse real? Matching drivers to their homerace to analyze overall performance at home and away from home.

EXEC usp_GetHomeCurse -- -> leave NULL for all or pass driver code (IE: HAM, VER, ALO, TSU)

--------------------------------------------------------------------------------------------------------------------------

-- #### Procedures for Pole-to-Win and Pole-to-Podium conversion rates ####

-- #12 Which Formula 1 drivers are most likely to win a race when starting from pole position?

EXEC usp_GetPoleToWin

-- #13 How often does the pole-sitter finish on the podium at each Grand Prix (minimum 5 races)?

EXEC usp_GetPoleToPodium

--------------------------------------------------------------------------------------------------------------------------

-- #### Procedure using the #TrioPodiums temp table ####

-- #14 HAM VER BOT dominance: Analyze how many GPs did this famous trio take the podium.

EXEC usp_GetTrioPodiums

--------------------------------------------------------------------------------------------------------------------------

-- #### Procedure ranking constructor pit-stop speed using DENSE_RANK() ####

-- #15 Which constructors have the fastest pit stops based on average pit-stop duration?

EXEC usp_GetConstructorPitStopRankings

--------------------------------------------------------------------------------------------------------------------------

-- Exploratory Query #1: 
-- Getting all the drivers and their cumulative wins / points.

    SELECT
        d.forename AS FirstName, 
        d.surname AS LastName,
        d.code AS DriverCode,
        DATEDIFF(year, d.dob, GETDATE()) AS CurrentAge,
        d.nationality AS Nationality,
        COUNT(CASE WHEN r.position = 1 THEN 1 END) AS Wins, 
        -- Using the driver standings to calculate the wins leads to inflated results. The standings are how each driver's stats are looking after each race.
        -- This is why a CASE WHEN with position = 1 is the most reliable way to look at wins and podiums.
        COUNT(CASE WHEN r.position >= 1 AND r.position <= 3 THEN 1 END) AS Podiums,
        ISNULL(CAST(AVG(r.position*1.00) AS DECIMAL (10,2)), 0) AS AvgPosition,
        SUM(r.points) AS Points,
        ISNULL(CAST(AVG(r.points*1.00) AS DECIMAL (10,2)), 0) AS AvgPoints
    FROM drivers d
    JOIN results r
        ON d.driverId = r.driverId
    GROUP BY
        d.code,
        d.forename,
        d.surname,
        d.dob,
        d.nationality
    ORDER BY points DESC;

-- Exploratory Query #2: 
-- Getting all the teams and their cumulative wins/points.

    WITH Team_Race_Wins AS(
        SELECT
            constructorId,
            COUNT(*) AS Race_Wins
        FROM results
        WHERE position = 1
        GROUP BY constructorId
    )
    -- A CTE was used to count all rows for each constructorId where the race position was 1
    SELECT 
        c.name AS Team,
        c.nationality AS Country,
        SUM(cr.points) AS Points,
        ISNULL(trw.Race_Wins, 0) AS RaceWins -- Instead of just selecting the column from the CTE, added ISNULL. Teams with no wins were showing NULL.
    FROM constructors c
    JOIN constructor_results cr
        ON c.constructorId = cr.constructorId
    LEFT JOIN Team_Race_Wins trw -- Changed INNER JOIN to LEFT JOIN, since it was removing teams with no wins
        ON cr.constructorId = trw.constructorId
    GROUP BY 
        c.name,
        c.nationality,
        trw.Race_Wins
    ORDER BY points DESC;

-- Exploratory Query #3: 
-- Getting all the races, removing country abbreviations, and adding the the podium scorers for those races.

    WITH PodiumScorers AS(
        SELECT
            r.raceId,
            --r.position AS PodiumPosition,
            --d.surname AS podium,
            CONCAT('#', r.position,': ', d.surname) AS Podium
        FROM drivers d
        JOIN results r
            ON d.driverId = r.driverId
        WHERE r.position <= 3
    )
    SELECT
        r.date AS RaceDate,
        r.name AS RaceName,
        c.name AS CircuitName,
        STRING_AGG(ps.podium, ', ') WITHIN GROUP (ORDER BY ps.Podium) AS RacePodium,
        CASE
            WHEN c.country = 'USA'THEN 'United States'
            WHEN c.country = 'UK' THEN 'United Kingdom'
            WHEN c.country = 'UAE' THEN 'United Arab Emirates'
            ELSE c.country
        END AS Country
    FROM races r
    JOIN PodiumScorers ps
        ON r.raceId = ps.raceId
    JOIN circuits c
        ON r.circuitId = c.circuitId
    GROUP BY
        r.year,
        r.name,
        r.date,
        c.name,
        c.country
    ORDER BY r.date DESC;

--------------------------------------------------------------------------------------------------------------------------

--  Below are the queries used turn the original three into stored procedures:

--------------------------------------------------------------------------------------------------------------------------

-- #1 Exploratory Query #1 Transformation: 

    DROP PROCEDURE IF EXISTS usp_GetDrivers;

    GO

    CREATE PROCEDURE usp_GetDrivers 
    @Year INT = NULL,
    @DriverCode CHAR(3) = NULL
    AS
    BEGIN
        SELECT
        d.forename AS FirstName, 
        d.surname AS LastName,
        d.code AS DriverCode,
        DATEDIFF(year, d.dob, GETDATE()) AS CurrentAge,
        d.nationality AS Nationality,
        COUNT(CASE WHEN r.position = 1 THEN 1 END) AS Wins, 
        COUNT(CASE WHEN r.position >= 1 AND r.position <= 3 THEN 1 END) AS Podiums,
        ISNULL(CAST(AVG(r.position*1.00) AS DECIMAL (10,2)), 0) AS AvgPosition,
        SUM(r.points) AS Points,
        ISNULL(CAST(AVG(r.points*1.00) AS DECIMAL (10,2)), 0) AS AvgPoints
        FROM drivers d
        JOIN results r
            ON d.driverId = r.driverId
        JOIN races rc
            ON r.raceId = rc.raceId
        WHERE (@year IS NULL OR rc.year = @Year) AND (@DriverCode IS NULL OR d.code = @DriverCode) -- Added year filter
        GROUP BY
            d.code,
            d.forename,
            d.surname,
            d.dob,
            d.nationality
        ORDER BY points DESC
    END;

    GO

-- #2 Exploratory Query #2 Transformation:

    DROP PROCEDURE IF EXISTS usp_GetTeams;

    GO

    CREATE PROCEDURE usp_GetTeams 
    @Year INT = NULL
    AS
    BEGIN
        WITH Team_Race_Wins AS(
            SELECT
                constructorId,
                COUNT(*) AS Race_Wins
            FROM results rs
            JOIN races r 
                ON rs.raceId = r.raceId
            WHERE position = 1 AND (@year IS NULL or r.year = @year) -- Added year filter
            GROUP BY constructorId
        )
        SELECT 
            c.name AS Team,
            c.nationality AS Country,
            SUM(cr.points) AS Points,
            ISNULL(trw.Race_Wins, 0) AS RaceWins 
        FROM constructors c
        JOIN constructor_results cr
            ON c.constructorId = cr.constructorId
        JOIN races r
            ON cr.raceId = r.raceId
        LEFT JOIN Team_Race_Wins trw 
            ON cr.constructorId = trw.constructorId
        WHERE (@year IS NULL OR r.year = @Year) -- Added year filter
        GROUP BY 
            c.name,
            c.nationality,
            trw.Race_Wins
        ORDER BY points DESC
    END;

    GO

-- #3 Exploratory Query #3 Transformation: 

    DROP PROCEDURE IF EXISTS usp_GetRaces;

    GO

    CREATE PROCEDURE usp_GetRaces
    @Year INT = NULL
    AS
    BEGIN
        WITH PodiumScorers AS(
            SELECT
                r.raceId,
                CONCAT('#', r.position,': ', d.surname) AS Podium
            FROM drivers d
            JOIN results r
                ON d.driverId = r.driverId
            WHERE r.position <= 3
        )
        SELECT
            r.date AS RaceDate,
            r.name AS RaceName,
            c.name AS CircuitName,
            STRING_AGG(ps.podium, ', ') WITHIN GROUP (ORDER BY ps.Podium) AS RacePodium,
            CASE
                WHEN c.country = 'USA'THEN 'United States'
                WHEN c.country = 'UK' THEN 'United Kingdom'
                WHEN c.country = 'UAE' THEN 'United Arab Emirates'
                ELSE c.country
            END AS Country
        FROM races r
        JOIN PodiumScorers ps
            ON r.raceId = ps.raceId
        JOIN circuits c
            ON r.circuitId = c.circuitId
        WHERE (@year IS NULL OR r.year = @year) -- Added year filter
        GROUP BY
            r.year,
            r.name,
            r.date,
            c.name,
            c.country
        ORDER BY r.date DESC
    END;

    GO

--------------------------------------------------------------------------------------------------------------------------

-- From 2006 to current year, F1 has had four regulation changes.
-- Regulation changes are exciting for fans because no one knows which drivers or teams (AKA: constructors) will come out on top.
-- The query below is creating a view to plug into additional queries. The race table is sort of "the heart" of this database.
-- By assigning eras to the raceIds through different time ranges, we can join the view and add it to the WHERE clause to see specific eras.

-- #4 Creating view to separate by era:

    DROP VIEW IF EXISTS vRegulationEras;

    GO

    CREATE VIEW vRegulationEras AS
    SELECT
        raceId,
        year,
        CASE 
            WHEN year >= 2006 AND year <= 2013 THEN 1
            WHEN year >= 2014 AND year <= 2021 THEN 2
            WHEN year >= 2022 AND year <= 2025 THEN 3
            ELSE 4
        END AS era_num,
        CASE
            WHEN year >= 2006 AND year <= 2013 THEN 'V8 Engine'
            WHEN year >= 2014 AND year <= 2021 THEN 'Turbo Hybrid V6 Engine'
            WHEN year >= 2022 AND year <= 2025 THEN 'Ground Effect Chassis'
            ELSE 'Active Aero, AKA: Mario Kart' 
        END AS era_name
            -- Top drivers such as Verstappen have joked that the current regulations remind them of Mario Kart boost mushrooms.
            -- We'll go with that name for era 4. The actual term is "Active Aero".
        FROM races;

    GO

--------------------------------------------------------------------------------------------------------------------------

-- #5 Which drivers dominated accross the regulation changes? 

DROP PROCEDURE IF EXISTS usp_GetDriverEraPoints;

GO

CREATE PROCEDURE usp_GetDriverEraPoints
@era_num INT = NULL
AS
BEGIN
    SELECT DISTINCT
        era_num,
        era_name
    FROM vRegulationEras
    WHERE era_num = @era_num

    IF @era_num  >= 1 AND @era_num <= 4
        BEGIN
            SELECT
                    d.forename AS FirstName, 
                    d.surname AS LastName,
                    d.code AS DriverCode,
                    COUNT(CASE WHEN r.position = 1 THEN 1 END) AS Wins, 
                    COUNT(CASE WHEN r.position >= 1 AND r.position <= 3 THEN 1 END) AS Podiums,
                    ISNULL(CAST(AVG(r.position*1.00) AS DECIMAL (10,2)), 0) AS AvgPosition,
                    SUM(r.points) AS Points,
                    ISNULL(CAST(AVG(r.points*1.00) AS DECIMAL (10,2)), 0) AS AvgPoints
                FROM drivers d
                JOIN results r
                    ON d.driverId = r.driverId
                JOIN vRegulationEras re -- Joining the era view
                    ON r.raceId = re.raceId
                WHERE re.era_num = @era_num -- Filtering based on the number passed to the variable
                GROUP BY
                    d.code,
                    d.forename,
                    d.surname,
                    d.dob,
                    d.nationality
            ORDER BY points DESC
        END
        ELSE
        BEGIN
            SELECT 'Select 1 through 4' AS Message;
        END
END;

GO

-- #6 Which teams were dominant in the constructor championships accross the eras?

DROP PROCEDURE IF EXISTS usp_GetConstructorEraDominance;

GO

CREATE PROCEDURE usp_GetConstructorEraDominance
@era_num INT = NULL
AS
BEGIN
        SELECT DISTINCT
            era_num,
            era_name
        FROM vRegulationEras
        WHERE era_num = @era_num

    IF @era_num  >= 1 AND @era_num <= 4
        BEGIN
            SELECT TOP 5
                DENSE_RANK() OVER (ORDER BY SUM(cr.points) DESC) AS ConstructorRank,
                c.name AS Team,
                SUM(cr.points) AS ConstructorPoints,
                SUM(SUM(cr.points)) OVER () AS TotalEraPoints,
                CONCAT(
                CAST(SUM(cr.points)*100 / SUM(SUM(cr.points)) OVER(PARTITION BY era_num)
                AS DECIMAL (5,2)
                ), '%') AS PctTotal
            FROM constructors c
            JOIN constructor_results cr
                ON c.constructorId = cr.constructorId
            JOIN vRegulationEras ve
                ON cr.raceId = ve.raceId
            WHERE era_num = @era_num
            GROUP BY
                ve.era_num,
                c.name
            ORDER BY ConstructorPoints DESC
        END
        ELSE
        BEGIN
            SELECT 'Select 1 through 4' AS Message;
        END
END;

GO

-- #7 Which drivers were dominant in the driver championships accross the eras?

DROP PROCEDURE IF EXISTS usp_GetDriverEraDominance;

GO

CREATE PROCEDURE usp_GetDriverEraDominance
@era_num INT = NULL
AS
BEGIN
        SELECT DISTINCT
            era_num,
            era_name
        FROM vRegulationEras
        WHERE era_num = @era_num

    IF @era_num  >= 1 AND @era_num <= 4
        BEGIN
            SELECT TOP 5
                DENSE_RANK() OVER (ORDER BY SUM(r.points) DESC) AS DriverRank,
                CONCAT(d.code, ' | ', d.forename, ' ', d.surname) AS Driver,
                SUM(r.points) AS DriverPoints,
                SUM(SUM(r.points)) OVER () AS TotalEraPoints,
                CONCAT(
                CAST(SUM(r.points)*100 / SUM(SUM(r.points)) OVER(PARTITION BY era_num)
                AS DECIMAL (5,2)
                ), '%') AS PctTotal
            FROM drivers d
            JOIN results r
                ON d.driverId = r.driverId
            JOIN vRegulationEras ve
                ON r.raceId = ve.raceId
            WHERE era_num = @era_num
            GROUP BY
                ve.era_num,
                d.code,
                CONCAT(d.code, ' | ', d.forename, ' ', d.surname)
            ORDER BY DriverPoints DESC
        END
        ELSE
        BEGIN
            SELECT 'Select 1 through 4' AS Message;
        END
END;

GO

--------------------------------------------------------------------------------------------------------------------------

-- The goal of the queries below is to explore the point and driver spread across countries / nationalities.

--------------------------------------------------------------------------------------------------------------------------

-- #8 Checking how many nationalities are in the dataset and leaving the data a little staged for the temp table creation.

    SELECT DISTINCT
        CONCAT('(', Nationality , ', Country',')') AS Nationality,
        COUNT(Nationality) AS Drivers
    FROM drivers
    GROUP BY Nationality
    ORDER BY Drivers DESC;

DROP PROCEDURE IF EXISTS usp_GetCountryDrivers;

GO

-- #9 and #10 are wrapped by the same usp_GetCountryDriver procedure below to execute the temp table creation and chained CTEs all at once, from the top

CREATE PROCEDURE usp_GetCountryDrivers
AS
BEGIN

-- #9 Making a temp table to map nationalities to countries. 

        DROP TABLE IF EXISTS #CountryMapping;

        CREATE TABLE #CountryMapping (
            Nationality VARCHAR (50),
            Country VARCHAR (50)
        );

        INSERT INTO #CountryMapping
            (Nationality, Country) VALUES -- Simply copied the nationality output from the previous query and added the rest of the query
            ('British', 'United Kingdom'),
            ('German', 'Germany'),
            ('Brazilian', 'Brazil'),
            ('French', 'France'),
            ('Japanese', 'Japan'),
            ('Italian', 'Italy'),
            ('Dutch', 'Netherlands'),
            ('Spanish', 'Spain'),
            ('Australian', 'Australia'),
            ('Russian', 'Russia'),
            ('American', 'United States'),
            ('Canadian', 'Canada'),
            ('Finnish', 'Finland'),
            ('Austrian', 'Austria'),
            ('Belgian', 'Belgium'),
            ('Indian', 'India'),
            ('Mexican', 'Mexico'),
            ('New Zealander', 'New Zealand'),
            ('Argentinian' , 'Argentina'),
            ('Chinese', 'China'),
            ('Colombian', 'Colombia'),
            ('Danish', 'Denmark'),
            ('Indonesian', 'Indonesia'),
            ('Monegasque', 'Monaco'),
            ('Polish', 'Poland'),
            ('Portuguese', 'Portugal'),
            ('Swedish', 'Sweden'),
            ('Swiss', 'Switzerland'),
            ('Thai', 'Thailand'),
            ('Venezuelan', 'Venezuela');

-- #10 Which countries have the most point producing drivers in the motorsport, and how do their top performers contribute to the overall score of for the country? 

    --Using chained CTEs to get the top 3 drivers per country.
        WITH DriverStats AS( -- Getting driver stats and adding row number based on points
            SELECT
                    d.driverId,
                    CONCAT('[', d.code,']', ' ', d.forename, ' ', d.surname, ' (',
                        ISNULL(CAST(
                            SUM(r.points)*100 / NULLIF(SUM(SUM(r.points)) OVER(PARTITION BY d.Nationality), 0)
                            AS DECIMAL (5,2)
                        ), 0), '%)'
                    ) AS Driver, 
                        -- This CONCAT line was originally for getting the driver code + name. -> CONCAT('[', d.code,']', ' ', d.forename, ' ', d.surname)
                        -- I wanted to add a % of total points contributed elsewhere in the query. 
                        -- About an hour was spent trying to get it to work, but the simplest way was to add the % inside the driver.
                        -- ISNULL was need to prevent drivers with NULL points showing as "%", while NULLIF had to be used to prevent divide by 0 errors.
                    ROW_NUMBER() OVER (PARTITION by d.nationality ORDER BY SUM(r.points) DESC) AS RankWithinCountry,
                    COUNT(CASE WHEN r.position = 1 THEN 1 END) AS Wins, 
                    COUNT(CASE WHEN r.position >= 1 AND r.position <= 3 THEN 1 END) AS Podiums,
                    SUM(r.points) AS Points,
                    d.nationality AS DriverNationality
            FROM results r
            JOIN drivers d
                ON r.driverId = d.driverId
        GROUP BY 
            d.Nationality, d.code, d.forename, d.surname, d.driverId
        ),
        Top3 AS( -- Narrowing down to the top 3 within the country
            SELECT
                STRING_AGG(Driver, ', ') WITHIN GROUP (ORDER BY RankWithinCountry) AS Top3, 
                DriverNationality AS T3_Nationality
            FROM DriverStats
            WHERE RankWithinCountry <= 3
            GROUP BY DriverNationality
        )
        SELECT
            cm.country AS Country,
            SUM(ds.Wins) AS Wins,
            SUM(ds.Podiums) AS Podiums,
            SUM(ds.Points) AS Points,
            NTILE(3) OVER (ORDER BY COUNT(ds.driverId) DESC) AS DriverCountBucket,
            COUNT(ds.driverID) AS DriverCount, -- Moved the count out of the first CTE due to each race being counted. This counts just individual IDs.
            t3.Top3 AS TopDrivers
        FROM DriverStats ds
        LEFT JOIN #CountryMapping cm
            ON ds.DriverNationality = cm.Nationality
        LEFT JOIN Top3 t3
            ON cm.Nationality = T3_Nationality
        GROUP BY 
            cm.Country,
            t3.Top3
        ORDER BY DriverCountBucket ASC, Points DESC, DriverCount DESC, Country ASC

END;

GO

-- #11 Is the home race curse real? Match drivers and their home races to analyze performance in non point scoring race (outside top 10)

DROP PROCEDURE IF EXISTS usp_GetHomeCurse;

GO

CREATE PROCEDURE usp_GetHomeCurse
@DriverCode CHAR(3) = NULL
AS
BEGIN
            DROP TABLE IF EXISTS #CountryMapping; -- Reusing previous temp table

            CREATE TABLE #CountryMapping (
                Nationality VARCHAR (50),
                Country VARCHAR (50)
            );

                INSERT INTO #CountryMapping
                    (Nationality, Country) VALUES
                    ('British', 'UK'), -- Had to change from United Kingdom to UK since not having UK was making the main query drop drivers -> Circuits uses UK
                    ('German', 'Germany'),
                    ('Brazilian', 'Brazil'),
                    ('French', 'France'),
                    ('Japanese', 'Japan'),
                    ('Italian', 'Italy'),
                    ('Dutch', 'Netherlands'),
                    ('Spanish', 'Spain'),
                    ('Australian', 'Australia'),
                    ('Russian', 'Russia'),
                    ('American', 'USA'), -- Had to change from United States to USA since not having USA was making the main query drop drivers -> Circuits uses USA
                    ('Canadian', 'Canada'),
                    ('Finnish', 'Finland'),
                    ('Austrian', 'Austria'),
                    ('Belgian', 'Belgium'),
                    ('Indian', 'India'),
                    ('Mexican', 'Mexico'),
                    ('New Zealander', 'New Zealand'),
                    ('Argentinian' , 'Argentina'),
                    ('Chinese', 'China'),
                    ('Colombian', 'Colombia'),
                    ('Danish', 'Denmark'),
                    ('Indonesian', 'Indonesia'),
                    ('Monegasque', 'Monaco'),
                    ('Polish', 'Poland'),
                    ('Portuguese', 'Portugal'),
                    ('Swedish', 'Sweden'),
                    ('Swiss', 'Switzerland'),
                    ('Thai', 'Thailand'),
                    ('Venezuelan', 'Venezuela');

    WITH HomeStats AS(
    SELECT
        d.driverId,
        CONCAT('[', d.code,']', ' ', d.forename, ' ', d.surname, ', ', d.nationality) AS Driver,
        cm.Country AS HomeCountry,
        COUNT(*) AS HomeRaceCount,
        COUNT(CASE WHEN r.position IS NULL OR r.position < 0 THEN 1 END) AS HomeDNFs,
        COUNT(CASE WHEN r.position >= 15 THEN 1 END) AS HomeOutsideMidfield,
        CAST(COUNT(CASE WHEN r.points = 0 THEN 1 END)*100.00/COUNT(*)AS DECIMAL (10,2)) AS HomePctOutsidePoints,
        CAST(COUNT(CASE WHEN r.position IS NULL OR r.position < 0 THEN 1 END)*100.00/COUNT(*)AS DECIMAL (10,2)) AS HomePctDNF,
        COUNT(CASE WHEN r.position >= 1 AND r.position <= 3 THEN 1 END) AS HomePodiums,
        COUNT(CASE WHEN r.position = 1 THEN 1 END) AS HomeWins,
        CAST(AVG(r.positionorder*1.00) AS DECIMAL (10,2)) AS HomeAvgPosition
    FROM drivers d
    JOIN results r
        ON d.driverId = r.driverId
    JOIN races rs
        ON r.raceId = rs.raceId
    JOIN circuits c 
        ON rs.circuitId = c.circuitId
    JOIN #CountryMapping cm
        ON d.nationality = cm.nationality
    WHERE cm.country = c.country AND (@DriverCode IS NULL OR d.code = @DriverCode)
    GROUP BY
        d.driverId, d.code, d.forename, d.surname, d.nationality, cm.Country
    HAVING COUNT(*) > 3 -- Filtering out drivers with low home race counts
    ),
    AwayStats AS( -- Repurposing previous CTE to show non-home stats to compare in main select
    SELECT
        d.driverId,
        COUNT(*) AS AwayRaceCount,
        COUNT(CASE WHEN r.position IS NULL OR r.position < 0 THEN 1 END) AS AwayDNFs,
        COUNT(CASE WHEN r.position >= 15 THEN 1 END) AS AwayOutsideMidfield,
        CAST(COUNT(CASE WHEN r.points = 0 THEN 1 END)*100.00/COUNT(*)AS DECIMAL (10,2)) AS AwayPctOutsidePoints,
        CAST(COUNT(CASE WHEN r.position IS NULL OR r.position < 0 THEN 1 END)*100.00/COUNT(*)AS DECIMAL (10,2)) AS AwayPctDNF,
        COUNT(CASE WHEN r.position >= 1 AND r.position <= 3 THEN 1 END) AS AwayPodiums,
        COUNT(CASE WHEN r.position = 1 THEN 1 END) AS AwayWins,
        CAST(AVG(r.positionorder*1.00) AS DECIMAL (10,2)) AS AwayAvgPosition
    FROM drivers d
    JOIN results r
        ON d.driverId = r.driverId
    JOIN races rs
        ON r.raceId = rs.raceId
    JOIN circuits c 
        ON rs.circuitId = c.circuitId
    JOIN #CountryMapping cm
        ON d.nationality = cm.nationality
    WHERE cm.country <> c.country AND (@DriverCode IS NULL OR d.code = @DriverCode) -- Using <> instead of = to get non-home races
    GROUP BY
        d.driverId, d.code, d.forename, d.surname, d.nationality, cm.Country
    HAVING COUNT(*) > 1 -- Filtering out one offs
    )
    SELECT
        h.Driver,
        h.HomeCountry,
        CONCAT('Home: ', h.HomeDNFs, ' | Away: ', a.AwayDNFs) AS DNFs,
        h.HomePctDNF - a.AwayPctDNF AS Home_vs_Away_DNF_Pct,
        CONCAT('Home: ', HomePctOutsidePoints, ' | Away: ', a.AwayPctOutsidePoints) AS PctOutsidePoints,
        h.HomePctOutsidePoints - a.AwayPctOutsidePoints AS Home_vs_Away_PctOutsidePoints,
        CONCAT('Home: ', h.HomeAvgPosition, ' | Away: ', a.AwayAvgPosition) AS Home_vs_Away_AvgPosition,
        h.HomeAvgPosition - a.AwayAvgPosition AS Home_vs_Away_AvgPos_Diff
    FROM HomeStats h
    JOIN AwayStats a
    ON h.driverId = a.driverId
    ORDER BY Home_vs_Away_DNF_Pct DESC, Home_vs_Away_AvgPos_Diff DESC
END;

GO

--------------------------------------------------------------------------------------------------------------------------

-- #12 Which Formula 1 drivers are most likely to win a race when starting from pole position?

DROP PROCEDURE IF EXISTS usp_GetPoleToWin;
GO

CREATE PROCEDURE usp_GetPoleToWin
AS
    BEGIN
        SELECT 
            CONCAT('[', d.code,'] ', d.forename, ' ', d.surname) AS Driver,
            COUNT(*) AS TotalPoles,
            SUM(CASE WHEN r.positionOrder = 1 THEN 1 ELSE 0 END) AS WinsFromPole,
            CAST((SUM(CASE WHEN r.positionOrder = 1 THEN 1 ELSE 0 END) * 100.00 / COUNT(*)) AS DECIMAL(10,2)) AS WinRatePercent
        FROM dbo.Results r
        JOIN dbo.Drivers d ON r.driverId = d.driverId
        WHERE r.grid = 1
        GROUP BY d.code, d.forename, d.surname
        HAVING COUNT(*) >= 5
        ORDER BY WinRatePercent DESC, WinsFromPole DESC;
    END;
GO

--------------------------------------------------------------------------------------------------------------------------

-- #13 How often does the pole-sitter finish on the podium at each Grand Prix (minimum 5 races)?

DROP PROCEDURE IF EXISTS usp_GetPoleToPodium;
GO

CREATE PROCEDURE usp_GetPoleToPodium
AS
    BEGIN
        SELECT 
            ra.name AS RaceName,
            COUNT(*) AS TotalRaces,
            SUM(CASE WHEN r.positionOrder <= 3 THEN 1 ELSE 0 END) AS PodiumsFromPole,
            CAST(ROUND(SUM(CASE WHEN r.positionOrder <= 3 THEN 1 ELSE 0 END) * 100.00 / COUNT(*), 2) AS DECIMAL(10,2)) AS PodiumRatePercent
        FROM dbo.Results r
        JOIN dbo.Races ra 
            ON r.raceId = ra.raceId
        WHERE r.grid = 1
        GROUP BY ra.name
        HAVING COUNT(*) >= 5
        ORDER BY PodiumRatePercent DESC;
    END;
GO

--------------------------------------------------------------------------------------------------------------------------

-- #14 HAM VER BOT dominance: Analyze how many GPs did this famous trio take the podium.

DROP PROCEDURE IF EXISTS usp_GetTrioPodiums;
GO

CREATE PROCEDURE usp_GetTrioPodiums
AS
BEGIN
    DROP TABLE IF EXISTS #TrioPodiums;

    WITH PodiumScorers AS ( -- Repurposing CTE from one of the initial queries
        SELECT
            r.raceId,
            r.positionOrder AS PodiumPosition,
            d.surname AS PodiumDriver,
            CONCAT('#', r.positionOrder, ': ', d.surname) AS PodiumEntry
        FROM dbo.Drivers d
        JOIN dbo.Results r
            ON d.driverId = r.driverId
        WHERE r.positionOrder <= 3
    )
    SELECT 
        ra.raceId,
        ra.year AS Season,
        ra.name AS RaceName,
        d.code AS DriverCode,
        ps.PodiumPosition,
        ps.PodiumDriver,
        ps.PodiumEntry
    INTO #TrioPodiums
    FROM dbo.Results r
    JOIN dbo.Drivers d
        ON r.driverId = d.driverId
    JOIN dbo.Races ra
        ON r.raceId = ra.raceId
    JOIN PodiumScorers ps
        ON r.raceId = ps.raceId
       AND r.positionOrder = ps.PodiumPosition
    WHERE r.positionOrder <= 3
      AND d.code IN ('HAM', 'VER', 'BOT');

    SELECT 
        Season,
        RaceName,
        STRING_AGG(PodiumEntry, ' | ') WITHIN GROUP (ORDER BY PodiumPosition ASC) AS PodiumOrder
    FROM #TrioPodiums
    GROUP BY raceId, Season, RaceName
    HAVING COUNT(DISTINCT DriverCode) = 3
    ORDER BY Season;
END;
GO


--------------------------------------------------------------------------------------------------------------------------

-- #15 Which constructors have the fastest pit stops based on average pit-stop duration?

DROP PROCEDURE IF EXISTS usp_GetConstructorPitStopRankings;
GO

CREATE PROCEDURE usp_GetConstructorPitStopRankings
AS
    BEGIN
        SELECT
            c.name AS ConstructorName,
            COUNT(*) AS TotalPitStops,
            ROUND(AVG(CAST(p.milliseconds AS FLOAT)) / 1000.0, 2) AS AvgPitStopSeconds,
            DENSE_RANK() OVER (ORDER BY AVG(CAST(p.milliseconds AS FLOAT)) ASC) AS SpeedRank
        FROM dbo.Pit_stops p
        JOIN dbo.Results r
            ON p.raceId = r.raceId
            AND p.driverId = r.driverId
        JOIN dbo.Constructors c
            ON r.constructorId = c.constructorId
        WHERE p.milliseconds < 60000 -- Excludes red-flag delays over 60 seconds
        GROUP BY c.name
        HAVING COUNT(*) >= 50
        ORDER BY SpeedRank ASC;
    END;
GO

--------------------------------------------------------------------------------------------------------------------------

-- Query ideas:
    -- Note: These are not necessarily all the ones we should do. We can just pick a few and think of others on the fly.
    --1 Top bad drivers: Which drivers had the most crashes and spins?
    --2 Is the home race curse real? Match drivers and their home races to analyze how many wins or points they scored. Done
    --3 Unluckiest drivers: Drivers with the most retirements caused by car issues.
    --4 Top and worst circuits by driver: Analyze which circuits do specific drivers perform better or worse in.
    --5 Races accross the world: Use the geographical data from the circuits table to show a map (if DBcode has that capability).
    --6 Pit stops
    --7 HAM VER BOT dominance: Analyze how many GPs did this famous trio take the podium. Done 
    --8 Which drivers have the best pole position to race win conversion rates? Done
    --9 Which circuits have the highest and lowest pole to podium conversion rates? Done
    --10 Which countries produce the best and worst drivers? Scatterplot visual Done