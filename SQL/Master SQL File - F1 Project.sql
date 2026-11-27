-- This Dataset is filtered from the 2006 Bahrain GP up to the 2026 Abu Dhabi GP.
-- At the time the dataset was downloaded and transformed, the latest race with results was the Las Vegas GP (Nov 22nd 2026)
-- The Qatar and Abu Dhabi GP are in the dataset, but they haven't happened as of 11/26/26.

--  The queries below are exploratory queries to ensure the data is solid after the transformation script:

-- Exploratory Query #1: 
    -- Getting all the drivers and their cumulative wins / points.

SELECT
    d.driverId,
    d.code,
    d.forename,
    d.surname,
    d.dob,
    d.nationality,
    COUNT(CASE WHEN r.position = 1 THEN 1 END) AS wins, 
    -- Using the driver standings to calculate the wins leads to inflated results.
    -- The standings are how each driver's stats are looking after each race.
    -- This is why a CASE WHEN with position = 1 is the most reliable way to look at wins.
    SUM(r.points) AS points
FROM drivers d
JOIN results r
    ON d.driverId = r.driverId
GROUP BY
    d.driverId,
    d.code,
    d.forename,
    d.surname,
    d.dob,
    d.nationality
ORDER BY wins DESC

--###### WIP
-- Exploratory Query #2: 
    -- Getting all the teams and their cumulative wins/points.

SELECT 
    c.constructorId,
    c.name,
    c.nationality,
    SUM(cr.points) points
FROM constructors c
JOIN constructor_results cr
    ON c.constructorId = cr.constructorId
GROUP BY 
    c.constructorId,
    c.name,
    c.nationality
ORDER BY points DESC

-- Exploratory Query #3: 
    -- Getting all the races, removing country abbreviations, and adding the race the podium scorers.
    -- A variable was used to better view each year.

--###### WIP

SELECT
    r.raceId,
    r.year,
    r.name,
    r.date,
    c.name,
    CASE
        WHEN c.country = 'USA'THEN 'United States'
        WHEN c.country = 'UK' THEN 'United Kingdom'
        WHEN c.country = 'UAE' THEN 'United Arab Emirates'
        ELSE c.country
    END AS country
FROM races r
JOIN circuits c
    ON r.circuitId = c.circuitId
WHERE r.year = 2026
ORDER BY r.date DESC

-- From 2006 to current year, F1 has had four regulation changes.
-- Regulation changes are exciting for fans because no one knows which drivers or teams (AKA: constructors) will come out on top.
-- The query below is creating a view to plug into additional queries. The race table is sort of "the heart" of this database.
-- By assigning eras to the raceIds through different time ranges, we can join the view and add it to the WHERE clause to see specific eras.

DROP VIEW IF EXISTS vRegulationEras

GO

CREATE VIEW vRegulationEras AS
SELECT
    raceId,
    year,
    CASE 
        WHEN year <= 2006 AND year <= 2013 THEN 1
        WHEN year <= 2014 AND year <= 2021 THEN 2
        WHEN year <= 2022 AND year <= 2025 THEN 3
        ELSE 4
    END AS era_num,
    CASE
        WHEN year <= 2006 AND year <= 2013 THEN 'V8 Engine'
        WHEN year <= 2014 AND year <= 2021 THEN 'Turbo Hybrid V6'
        WHEN year <= 2022 AND year <= 2025 THEN 'Ground Effect Chassis'
        ELSE 'Mario Kart' 
    END AS era_name
        -- Top drivers such as Verstappen have joked that the current regulations remind them of Mario Kart boost mushrooms.
        -- We'll go with that name for era 4.
        -- The actual term is "Active Aero".
    FROM races;

GO

-- Query ideas:
    --1 Top bad drivers: Which drivers had the most crashes and spins?
    --2 Is the home race curse real? Match drivers and their home races to analyze how many wins or points they scored.
    --3 Unluckiest drivers: Drivers with the most retirements caused by car issues.
    --4 Top circuits by driver: Analyze which circuits do specific drivers perform better in.
    --5 Worst circuits by driver: Analyze which circuits do specific drivers perform worse in.
    --6 Races accross the world: Use the geographical data from the circuits table to show a map (if DBcode has that capability).
    --7 Pit stops
    --8 HAM VER BOT dominance: Analyze how many GPs did this famous trio take the podium. 