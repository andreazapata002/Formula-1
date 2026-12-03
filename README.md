# Formula-1 Analysis

This Dataset is filtered from the 2006 Bahrain GP up to the 2026 Abu Dhabi GP. At the time the dataset was downloaded and transformed, the latest race with results was the Las Vegas GP (Nov 22nd 2026). The Qatar and Abu Dhabi races are present in the dataset, but they haven't happened as of 11/26/26.

The raw CSVs were downloaded from Kaggle (URL: https://www.kaggle.com/datasets/jtrotman/formula-1-race-data/data), and Google Antigravity was used to transform them into SQL scripts to create and populate the tables (CSV -> Python -> SQL). After the conversion was done and the statements were run, the dataset was heavily queried to ensure the results were solid, using the knowledge we have of Formula 1 to ensure that the data is solid.

The goal of this project was to mainly analyze team and driver performance through the different Formula 1 Eras, to determine which drivers and constructors were dominant during each era. In this 2006 - 2026 subset of the data, there are 4 distinct eras.

In addition to the previous goal, we also wanted to check on popular online references about F1: The driver "home race curse", as well as the HAM (Lewis Hamilton) VER (Max Verstappen) BOT (Valtteri Bottas) dominance, which viewers mentioned caused screen damage on televisions because of how long they dominated races for.

After the initial round of prompts, a prompt asking what tool we could use to generate an ER diagram to reference while working on the queries, and Antigravity (Neon Very High) generated the diagrams.

The Python script and SQL files can be found inside "Database Creation" inside main. The ER diagram can be found inside the "ER" folder inside main.

Below are the prompts that were used to filter and transform the raw data.

# **##### Original Antigravity prompt #####**



We are working on a college final project for Intermediate Analytics, CAP 2761C. This project will consist of Transact-SQL analysis of the Formula 1 Kaggle dataset, which I've downloaded and attached in a folder as the raw CSVs. 



We want to filter this from the year 2006 onwards and make it into an Azure database so we can connect it to Transact-SQL and commit changes via GitHub. I attempted to manually clean up and filter the datasets, but there are too many CSVs, making the margin for human error quite high. Due to this, I want to do the filtering and cleanup. via a Python script. 



Develop a modular Python script that will do these changes and clean up the dataset.



When developing the script, add notes explaining what everything is doing and comparing it to the SQL keywords and actions so I can get an idea of what is happening since I've never used Python before. These notes should not be inside the actual Python script, rather on top or below it. I would also like to have a glossary of these keywords at the very end. 



# **##### Prompt after running through Gemini Neon (High) #####**



We are working on a college final project for Intermediate Analytics (CAP 2761C) consisting of Transact-SQL analysis of the Formula 1 Kaggle dataset, which is attached in my folder as the raw CSVs.



We want to filter this dataset from the year 2006 onward and load it into a pre-created empty Azure SQL Database (no local SQL Server and no live database connection from Python) so we can query it in VS Code with T-SQL and track our files via GitHub. Manually cleaning the CSVs has too high a margin for error, so I want to do the filtering, cleanup, and SQL generation with a modular Python (`pandas`) script.



First, inspect the actual CSV filenames, column headers, data types, and max string lengths in the attached folder so the schema matches the real files with zero guesswork.



Then develop a modular Python script (`transform\_f1.py`) that outputs two UTF-8 T-SQL files (`01\_create\_tables.sql` and `02\_insert\_data.sql`) while handling these specific dataset and Azure SQL requirements:

1. No `CREATE DATABASE` or `USE` statements: I will create the empty database in the Azure Portal and run the scripts directly against it in VS Code.
2. Literal `\\N` NULLs: Parse `\\N` strings as true SQL `NULL`s (never text and never `0`).
3. Nullable integers: Strip `.0` decimals that pandas adds to nullable integer columns (`position`, `number`, `milliseconds`, `alt`, `fastestLap`, `rank`, etc.) while preserving `NULL`.
4. Exclude `lap\_times.csv`: Skip `lap\_times.csv` to keep the database small and fast for Azure SQL Basic/Free tier and GitHub.
5. 2006+ cascading filter \& FK integrity: Filter `races.csv` to `year >= 2006`, cascade valid `raceId`s to all child tables (`results`, `qualifying`, `pit\_stops`, `driver\_standings`, `constructor\_standings`, `constructor\_results`, and `sprint\_results` if present), and filter parent lookup tables (`seasons`, `circuits`, `drivers`, `constructors`) down to only IDs referenced by the 2006+ data (keep all of `status.csv`). Order table creation and inserts parent-first with proper PKs and FKs.
Unicode \& quote escaping: Use `NVARCHAR` sized safely from actual max lengths, prefix SQL text values with `N'...'` for accented names (e.g., Räikkönen, Pérez, São Paulo), and escape single quotes (`'` -> `''`).
6. T-SQL batch limits \& numeric types: Batch multi-row `INSERT INTO ... VALUES` statements at 500 rows (well under SQL Server's 1,000-row limit) separated by `GO`, with `SET NOCOUNT ON;` at the top. Use `BIGINT` for `milliseconds` and appropriate `DECIMAL` precision for `points`, `lat`, `lng`, and `fastestLapSpeed`.
7. Integrity verification baseline: At the end of the Python run, print exact row counts per table, min/max season year, sum of `results.points`, non-null count of `results.milliseconds`, and sum of `results.milliseconds` so I can verify them in Azure SQL after loading.



Learning \& formatting requirements (I have never used Python before):

1. Keep the `transform\_f1.py` file clean (no teaching notes inside the script itself).
2. In your response (above or below each module), break the script down into logical modules and explain what each part does by comparing it to SQL keywords and actions.
3. At the very end, include a categorized glossary of the Python keywords, functions, methods, and operators used in the script with their SQL equivalents.



# **##### Additional request to modify the names with special characters #####**



There will be some annoyances when querying the dataset if the names like Kimi Räikkönen or Sergio Pérez are left with the accents and special characters like the umlauts. I would like for those special characters to be transformed into variants that can be written with a plain keyboard with zero special characters



***##### After this previous prompt Gemini Neon (High) generated a replacement for bullet point #6 for the Antigravity prompt #####***

6. Plain-ASCII transliteration \& quote escaping: Normalize all accented/special Unicode characters in text columns into plain US-keyboard ASCII equivalents (e.g., Räikkönen -> Raikkonen, Pérez -> Perez, Hülkenberg -> Hulkenberg, São Paulo -> Sao Paulo, Nürburgring -> Nurburgring) so queries never require special characters under Azure SQL's default accent-sensitive collation. Use Python's built-in `unicodedata` (`NFKD`) with an explicit pre-mapping for non-decomposable letters (`ß` -> `ss`, `ø` -> `o`, `ł` -> `l`, `æ` -> `ae`, `œ` -> `oe`, `đ` -> `d`, plus curly quotes/dashes to standard ASCII) so no characters are silently deleted. Because all output text will be pure ASCII, use `VARCHAR(n)` (sized safely from actual max lengths) and standard `'...'` SQL string literals (no `N` prefix), still escaping single quotes (`'` -> `''`). In the verification baseline at the end, confirm 0 non-ASCII characters remain across all exported tables and print a few sample converted driver/circuit names.


# **##### Final Antigravity prompt (Run with Neon - Extra high) #####**


We are working on a college final project for Intermediate Analytics (CAP 2761C) consisting of Transact-SQL analysis of the Formula 1 Kaggle dataset, which is attached in my folder as the raw CSVs.



We want to filter this dataset from the year 2006 onward and load it into a pre-created empty Azure SQL Database (no local SQL Server and no live database connection from Python) so we can query it in VS Code with T-SQL and track our files via GitHub. Manually cleaning the CSVs has too high a margin for error, so I want to do the filtering, cleanup, and SQL generation with a modular Python (`pandas`) script.



First, inspect the actual CSV filenames, column headers, data types, and max string lengths in the attached folder so the schema matches the real files with zero guesswork.



Then develop a modular Python script (`transform\_f1.py`) that outputs two UTF-8 T-SQL files (`01\_create\_tables.sql` and `02\_insert\_data.sql`) while handling these specific dataset and Azure SQL requirements:

1\. No `CREATE DATABASE` or `USE` statements: I will create the empty database in the Azure Portal and run the scripts directly against it in VS Code.

2\. Literal `\\N` NULLs: Parse `\\N` strings as true SQL `NULL`s (never text and never `0`).

3\. Nullable integers: Strip `.0` decimals that pandas adds to nullable integer columns (`position`, `number`, `milliseconds`, `alt`, `fastestLap`, `rank`, etc.) while preserving `NULL`.

4\. Exclude `lap\_times.csv`: Skip `lap\_times.csv` to keep the database small and fast for Azure SQL Basic/Free tier and GitHub.

5\. 2006+ cascading filter \& FK integrity: Filter `races.csv` to `year >= 2006`, cascade valid `raceId`s to all child tables (`results`, `qualifying`, `pit\_stops`, `driver\_standings`, `constructor\_standings`, `constructor\_results`, and `sprint\_results` if present), and filter parent lookup tables (`seasons`, `circuits`, `drivers`, `constructors`) down to only IDs referenced by the 2006+ data (keep all of `status.csv`). Order table creation and inserts parent-first with proper PKs and FKs.

6\. Plain-ASCII transliteration \& quote escaping: Normalize all accented/special Unicode characters in text columns into plain US-keyboard ASCII equivalents (e.g., Räikkönen -> Raikkonen, Pérez -> Perez, Hülkenberg -> Hulkenberg, São Paulo -> Sao Paulo, Nürburgring -> Nurburgring) so queries never require special characters under Azure SQL's default accent-sensitive collation. Use Python's built-in `unicodedata` (`NFKD`) with an explicit pre-mapping for non-decomposable letters (`ß` -> `ss`, `ø` -> `o`, `ł` -> `l`, `æ` -> `ae`, `œ` -> `oe`, `đ` -> `d`, plus curly quotes/dashes to standard ASCII) so no characters are silently deleted. Because all output text will be pure ASCII, use `VARCHAR(n)` (sized safely from actual max lengths) and standard `'...'` SQL string literals (no `N` prefix), still escaping single quotes (`'` -> `''`). In the verification baseline at the end, confirm 0 non-ASCII characters remain across all exported tables and print a few sample converted driver/circuit names.

7\. T-SQL batch limits \& numeric types: Batch multi-row `INSERT INTO ... VALUES` statements at 500 rows (well under SQL Server's 1,000-row limit) separated by `GO`, with `SET NOCOUNT ON;` at the top. Use `BIGINT` for `milliseconds` and appropriate `DECIMAL` precision for `points`, `lat`, `lng`, and `fastestLapSpeed`.

8\. Integrity verification baseline: At the end of the Python run, print exact row counts per table, min/max season year, sum of `results.points`, non-null count of `results.milliseconds`, and sum of `results.milliseconds` so I can verify them in Azure SQL after loading.



Learning \& formatting requirements (I have never used Python before):

\- Keep the `transform\_f1.py` file clean (no teaching notes inside the script itself).

\- In your response (above or below each module), break the script down into logical modules and explain what each part does by comparing it to SQL keywords and actions.

\- At the very end, include a categorized glossary of the Python keywords, functions, methods, and operators used in the script with their SQL equivalents.


# **##### Adding back the lap times #####**



The lap times had been removed from the original prompt to keep the size of the database down, but I didn't remember that the limit on the free student Azure tier is actually 2 GB, and the dataset got trimmed down from 1950 - 2026 to 2006 - 2026, greatly reducing the amount of rows in the lap time table. 



***##### Prompt used in Antigravity #####***

Update `transform\_f1.py` to also include `lap\_times.csv` filtered from 2006 onward, while keeping `01\_create\_tables.sql` and `02\_insert\_data.sql` intact so I don't have to reload the other 13 tables if they are already in Azure.



First, inspect `lap\_times.csv` in `raw\_dataset/` to verify its exact columns, data types, null/\\N values, and max string lengths.



Then extend `transform\_f1.py` with these requirements:

1\. Cascading filter \& FK check: Filter `lap\_times.csv` to rows whose `raceId` is in the 2006+ `valid\_race\_ids` set. Verify that every `driverId` in the filtered lap times exists in the exported `Drivers` table (and report if any missing driver IDs would need to be added).

2\. Separate schema file (`03\_create\_laptimes.sql`): Create the `LapTimes` table with composite `PRIMARY KEY (raceId, driverId, lap)` and Foreign Keys referencing `Races(raceId)` and `Drivers(driverId)`. Use `VARCHAR` (plain ASCII) for the `time` column and `INT` (or `BIGINT` if needed) for `milliseconds`. No `CREATE DATABASE` or `USE` statements.

3\. Chunked insert files: Because 2006+ lap times has \~400k+ rows, do NOT put them into `02\_insert\_data.sql`. Instead, split the inserts into multiple smaller UTF-8 files of roughly 100,000 rows each (e.g., `04\_insert\_laptimes\_part1.sql`, `04\_insert\_laptimes\_part2.sql`, etc.) so VS Code opens them quickly and GitHub stays well below file-size warnings. Use `SET NOCOUNT ON;`, 1,000 rows per `INSERT INTO ... VALUES` batch (SQL Server's max), and `GO` separators.

4\. Verification baseline update: Print the exact filtered `LapTimes` row count, min/max `lap`, non-null count of `milliseconds`, sum of `milliseconds`, and confirm 0 non-ASCII characters remain.

5\. Keep `transform\_f1.py` clean (no teaching notes inside the `.py` file), and briefly explain in your response only the new Python changes added for `LapTimes`.






