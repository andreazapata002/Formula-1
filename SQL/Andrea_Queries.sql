-- Andrea's Formula 1 SQL Queries

   -- 7. HAM VER BOT dominance: Analyze how many GPs did this famous trio take the podium. 
   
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

   
   
    --8. Which drivers have the best pole position to race win conversion rates?


SELECT 
    d.forename,
    d.surname, 
    COUNT(*) AS TotalPoles,
    SUM(CASE WHEN r.positionOrder = 1 THEN 1 ELSE 0 END) AS WinsFromPole,
    ROUND(SUM(CASE WHEN r.positionOrder = 1 THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS WinRatePercent
FROM dbo.Results r
JOIN dbo.Drivers d ON r.driverId = d.driverId
WHERE r.grid = 1
GROUP BY d.forename, d.surname
HAVING COUNT(*) >= 5
ORDER BY WinRatePercent DESC;




    --9. Which circuits have the highest and lowest pole to podium conversion rates?


SELECT 
    ra.name AS RaceName,
    COUNT(*) AS TotalRaces,
    SUM(CASE WHEN r.positionOrder <= 3 THEN 1 ELSE 0 END) AS PodiumsFromPole,
    ROUND(SUM(CASE WHEN r.positionOrder <= 3 THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS PodiumRatePercent
FROM dbo.Results r
JOIN dbo.Races ra 
    ON r.raceId = ra.raceId
WHERE r.grid = 1
GROUP BY ra.name
HAVING COUNT(*) >= 5
ORDER BY PodiumRatePercent DESC;