-- This Dataset is filtered from the 2006 Bahrain GP up to the 2026 Abu Dhabi GP.
-- At the time the dataset was downloaded and transformed, the latest race with results was the Las Vegas GP (Nov 22nd 2026)
-- The Qatar and Abu Dhabi GP are in the dataset, but they have no results.


-- Exploratory queries making sure the data is solid after the transformation script:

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

-- This is an example using the top 10 drivers, but

SELECT 
    raceId,
    year,
    circuitId,
    name,
    date
FROM races
ORDER BY date ASC