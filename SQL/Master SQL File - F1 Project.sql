-- This Dataset is filtered from the 2006 Bahrain GP up to the 2026 Abu Dhabi GP.
-- At the time the dataset was downloaded and transformed, the latest race with results was the Las Vegas GP (Nov 22nd 2026)
-- The Qatar and Abu Dhabi GP are in the dataset, but they have no results.


--  The queries below are exploratory queries to ensure the data is solid after the transformation script:

-- Getting all the drivers and their cumulative wins / points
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

-- Getting all the teams 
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

--Getting all the 2026 races and removing country abbreviations
SELECT
    r.raceId,
    r.year,
    r.name,
    r.date,
    c.name,
    CASE
        WHEN c.country = 'USA'THEN REPLACE(c.country, 'USA', 'United States')
        WHEN c.country = 'UK' THEN REPLACE(c.country, 'UK', 'United Kingdom')
        WHEN c.country = 'UAE' THEN REPLACE(c.country, 'UAE', 'United Arab Emirates')
        ELSE c.country
    END AS country
FROM races r
JOIN circuits c
    ON r.circuitId = c.circuitId
WHERE r.year = 2026
ORDER BY r.date DESC