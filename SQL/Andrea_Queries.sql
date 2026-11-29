-- Andrea's Formula 1 SQL Queries

    --1. Which Formula 1 drivers are most likely to win a race when starting from pole position?


SELECT 
    d.forename,
    d.surname, 
    COUNT(*) AS TotalPoles,
    SUM(CASE WHEN r.positionOrder = 1 THEN 1 ELSE 0 END) AS WinsFromPole,
   CAST(ROUND(SUM(CASE WHEN r.positionOrder = 1 THEN 1 ELSE 0 END) * 100.00 / COUNT(*), 2) AS DECIMAL(10,2)) AS WinRatePercent
FROM dbo.Results r
JOIN dbo.Drivers d ON r.driverId = d.driverId
WHERE r.grid = 1
GROUP BY d.forename, d.surname
HAVING COUNT(*) >= 5
ORDER BY WinRatePercent DESC;




    --2. How often does the pole-sitter finish on the podium at each Grand Prix (minimum 5 races)?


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




-- 3. HAM VER BOT dominance: Analyze how many GPs did this famous trio take the podium. 

   
DROP TABLE IF EXISTS #TrioPodiums;

SELECT 
    ra.raceId,
    ra.year AS Season,
    ra.name AS RaceName,
    d.code AS DriverCode
INTO #TrioPodiums
FROM dbo.Results r
JOIN dbo.Drivers d ON r.driverId = d.driverId
JOIN dbo.Races ra ON r.raceId = ra.raceId
WHERE r.positionOrder <= 3
  AND d.code IN ('HAM', 'VER', 'BOT');

  SELECT 
    Season,
    RaceName
FROM #TrioPodiums
GROUP BY raceId, Season, RaceName
HAVING COUNT(DISTINCT DriverCode) = 3
ORDER BY Season;




-- 4. Ranking Formula 1 constructors by fastest average pit stop time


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