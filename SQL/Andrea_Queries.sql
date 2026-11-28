-- Andrea's Formula 1 SQL Queries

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
    ROUND(
        SUM(CASE WHEN r.positionOrder <= 3 THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 
        2
    ) AS PodiumRatePercent
FROM dbo.Results r
JOIN dbo.Races ra 
    ON r.raceId = ra.raceId
WHERE r.grid = 1
GROUP BY ra.name
HAVING COUNT(*) >= 5
ORDER BY PodiumRatePercent DESC;