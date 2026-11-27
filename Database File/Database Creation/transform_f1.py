from __future__ import annotations

from dataclasses import dataclass
from decimal import Decimal
from pathlib import Path
import re
import sys
import unicodedata

import pandas as pd


# =============================================================================
# Module 1: Configuration & Schema Metadata
# =============================================================================

BASE_DIR = Path(__file__).resolve().parent
RAW_DATA_DIR = BASE_DIR / "Raw dataset"
OUTPUT_DIR = BASE_DIR

CREATE_TABLES_SQL_PATH = OUTPUT_DIR / "01_create_tables.sql"
INSERT_DATA_SQL_PATH = OUTPUT_DIR / "02_insert_data.sql"
CREATE_LAPTIMES_SQL_PATH = OUTPUT_DIR / "03_create_laptimes.sql"
INSERT_LAPTIMES_PREFIX = "04_insert_laptimes_part"

MIN_SEASON_YEAR = 2006
INSERT_BATCH_SIZE = 500
LAP_TIMES_BATCH_SIZE = 1000
LAP_TIMES_ROWS_PER_FILE = 100_000
EXCLUDED_CSV_FILES = {"lap_times.csv"}

ASCII_PRE_MAP = str.maketrans(
    {
        "ß": "ss",
        "ẞ": "SS",
        "ø": "o",
        "Ø": "O",
        "ł": "l",
        "Ł": "L",
        "æ": "ae",
        "Æ": "AE",
        "œ": "oe",
        "Œ": "OE",
        "đ": "d",
        "Đ": "D",
        "\u2018": "'",
        "\u2019": "'",
        "\u201c": '"',
        "\u201d": '"',
        "\u2013": "-",
        "\u2014": "-",
        "\u2212": "-",
        "\u2026": "...",
        "\u00a0": " ",
    }
)


@dataclass(frozen=True)
class ColumnSpec:
    name: str
    sql_type: str
    nullable: bool = False


@dataclass(frozen=True)
class ForeignKeySpec:
    column: str
    ref_table: str
    ref_column: str


@dataclass(frozen=True)
class TableSpec:
    name: str
    csv_file: str
    columns: tuple[ColumnSpec, ...]
    primary_key: tuple[str, ...]
    foreign_keys: tuple[ForeignKeySpec, ...] = ()
    optional: bool = False


TABLE_SPECS: tuple[TableSpec, ...] = (
    TableSpec(
        name="seasons",
        csv_file="seasons.csv",
        columns=(
            ColumnSpec("year", "INT"),
            ColumnSpec("url", "VARCHAR(100)"),
        ),
        primary_key=("year",),
    ),
    TableSpec(
        name="circuits",
        csv_file="circuits.csv",
        columns=(
            ColumnSpec("circuitId", "INT"),
            ColumnSpec("circuitRef", "VARCHAR(50)"),
            ColumnSpec("name", "VARCHAR(100)"),
            ColumnSpec("location", "VARCHAR(50)"),
            ColumnSpec("country", "VARCHAR(50)"),
            ColumnSpec("lat", "DECIMAL(9, 6)", nullable=True),
            ColumnSpec("lng", "DECIMAL(9, 6)", nullable=True),
            ColumnSpec("alt", "INT", nullable=True),
            ColumnSpec("url", "VARCHAR(150)"),
        ),
        primary_key=("circuitId",),
    ),
    TableSpec(
        name="drivers",
        csv_file="drivers.csv",
        columns=(
            ColumnSpec("driverId", "INT"),
            ColumnSpec("driverRef", "VARCHAR(50)"),
            ColumnSpec("number", "INT", nullable=True),
            ColumnSpec("code", "VARCHAR(5)", nullable=True),
            ColumnSpec("forename", "VARCHAR(50)"),
            ColumnSpec("surname", "VARCHAR(50)"),
            ColumnSpec("dob", "DATE"),
            ColumnSpec("nationality", "VARCHAR(50)"),
            ColumnSpec("url", "VARCHAR(150)"),
        ),
        primary_key=("driverId",),
    ),
    TableSpec(
        name="constructors",
        csv_file="constructors.csv",
        columns=(
            ColumnSpec("constructorId", "INT"),
            ColumnSpec("constructorRef", "VARCHAR(50)"),
            ColumnSpec("name", "VARCHAR(50)"),
            ColumnSpec("nationality", "VARCHAR(50)"),
            ColumnSpec("url", "VARCHAR(150)"),
        ),
        primary_key=("constructorId",),
    ),
    TableSpec(
        name="status",
        csv_file="status.csv",
        columns=(
            ColumnSpec("statusId", "INT"),
            ColumnSpec("status", "VARCHAR(50)"),
        ),
        primary_key=("statusId",),
    ),
    TableSpec(
        name="races",
        csv_file="races.csv",
        columns=(
            ColumnSpec("raceId", "INT"),
            ColumnSpec("year", "INT"),
            ColumnSpec("round", "INT"),
            ColumnSpec("circuitId", "INT"),
            ColumnSpec("name", "VARCHAR(100)"),
            ColumnSpec("date", "DATE"),
            ColumnSpec("time", "TIME(0)", nullable=True),
            ColumnSpec("url", "VARCHAR(150)"),
            ColumnSpec("fp1_date", "DATE", nullable=True),
            ColumnSpec("fp1_time", "TIME(0)", nullable=True),
            ColumnSpec("fp2_date", "DATE", nullable=True),
            ColumnSpec("fp2_time", "TIME(0)", nullable=True),
            ColumnSpec("fp3_date", "DATE", nullable=True),
            ColumnSpec("fp3_time", "TIME(0)", nullable=True),
            ColumnSpec("quali_date", "DATE", nullable=True),
            ColumnSpec("quali_time", "TIME(0)", nullable=True),
            ColumnSpec("sprint_date", "DATE", nullable=True),
            ColumnSpec("sprint_time", "TIME(0)", nullable=True),
        ),
        primary_key=("raceId",),
        foreign_keys=(
            ForeignKeySpec("year", "seasons", "year"),
            ForeignKeySpec("circuitId", "circuits", "circuitId"),
        ),
    ),
    TableSpec(
        name="results",
        csv_file="results.csv",
        columns=(
            ColumnSpec("resultId", "INT"),
            ColumnSpec("raceId", "INT"),
            ColumnSpec("driverId", "INT"),
            ColumnSpec("constructorId", "INT"),
            ColumnSpec("number", "INT", nullable=True),
            ColumnSpec("grid", "INT", nullable=True),
            ColumnSpec("position", "INT", nullable=True),
            ColumnSpec("positionText", "VARCHAR(10)"),
            ColumnSpec("positionOrder", "INT"),
            ColumnSpec("points", "DECIMAL(6, 2)"),
            ColumnSpec("laps", "INT"),
            ColumnSpec("time", "VARCHAR(20)", nullable=True),
            ColumnSpec("milliseconds", "BIGINT", nullable=True),
            ColumnSpec("fastestLap", "INT", nullable=True),
            ColumnSpec("rank", "INT", nullable=True),
            ColumnSpec("fastestLapTime", "VARCHAR(20)", nullable=True),
            ColumnSpec("fastestLapSpeed", "DECIMAL(7, 3)", nullable=True),
            ColumnSpec("statusId", "INT"),
        ),
        primary_key=("resultId",),
        foreign_keys=(
            ForeignKeySpec("raceId", "races", "raceId"),
            ForeignKeySpec("driverId", "drivers", "driverId"),
            ForeignKeySpec("constructorId", "constructors", "constructorId"),
            ForeignKeySpec("statusId", "status", "statusId"),
        ),
    ),
    TableSpec(
        name="qualifying",
        csv_file="qualifying.csv",
        columns=(
            ColumnSpec("qualifyId", "INT"),
            ColumnSpec("raceId", "INT"),
            ColumnSpec("driverId", "INT"),
            ColumnSpec("constructorId", "INT"),
            ColumnSpec("number", "INT"),
            ColumnSpec("position", "INT"),
            ColumnSpec("q1", "VARCHAR(15)", nullable=True),
            ColumnSpec("q2", "VARCHAR(15)", nullable=True),
            ColumnSpec("q3", "VARCHAR(15)", nullable=True),
        ),
        primary_key=("qualifyId",),
        foreign_keys=(
            ForeignKeySpec("raceId", "races", "raceId"),
            ForeignKeySpec("driverId", "drivers", "driverId"),
            ForeignKeySpec("constructorId", "constructors", "constructorId"),
        ),
    ),
    TableSpec(
        name="pit_stops",
        csv_file="pit_stops.csv",
        columns=(
            ColumnSpec("raceId", "INT"),
            ColumnSpec("driverId", "INT"),
            ColumnSpec("stop", "INT"),
            ColumnSpec("lap", "INT"),
            ColumnSpec("time", "TIME(0)"),
            ColumnSpec("duration", "VARCHAR(15)", nullable=True),
            ColumnSpec("milliseconds", "BIGINT", nullable=True),
        ),
        primary_key=("raceId", "driverId", "stop"),
        foreign_keys=(
            ForeignKeySpec("raceId", "races", "raceId"),
            ForeignKeySpec("driverId", "drivers", "driverId"),
        ),
    ),
    TableSpec(
        name="driver_standings",
        csv_file="driver_standings.csv",
        columns=(
            ColumnSpec("driverStandingsId", "INT"),
            ColumnSpec("raceId", "INT"),
            ColumnSpec("driverId", "INT"),
            ColumnSpec("points", "DECIMAL(6, 2)"),
            ColumnSpec("position", "INT", nullable=True),
            ColumnSpec("positionText", "VARCHAR(10)"),
            ColumnSpec("wins", "INT"),
        ),
        primary_key=("driverStandingsId",),
        foreign_keys=(
            ForeignKeySpec("raceId", "races", "raceId"),
            ForeignKeySpec("driverId", "drivers", "driverId"),
        ),
    ),
    TableSpec(
        name="constructor_standings",
        csv_file="constructor_standings.csv",
        columns=(
            ColumnSpec("constructorStandingsId", "INT"),
            ColumnSpec("raceId", "INT"),
            ColumnSpec("constructorId", "INT"),
            ColumnSpec("points", "DECIMAL(6, 2)"),
            ColumnSpec("position", "INT"),
            ColumnSpec("positionText", "VARCHAR(10)"),
            ColumnSpec("wins", "INT"),
        ),
        primary_key=("constructorStandingsId",),
        foreign_keys=(
            ForeignKeySpec("raceId", "races", "raceId"),
            ForeignKeySpec("constructorId", "constructors", "constructorId"),
        ),
    ),
    TableSpec(
        name="constructor_results",
        csv_file="constructor_results.csv",
        columns=(
            ColumnSpec("constructorResultsId", "INT"),
            ColumnSpec("raceId", "INT"),
            ColumnSpec("constructorId", "INT"),
            ColumnSpec("points", "DECIMAL(6, 2)"),
            ColumnSpec("status", "VARCHAR(5)", nullable=True),
        ),
        primary_key=("constructorResultsId",),
        foreign_keys=(
            ForeignKeySpec("raceId", "races", "raceId"),
            ForeignKeySpec("constructorId", "constructors", "constructorId"),
        ),
    ),
    TableSpec(
        name="sprint_results",
        csv_file="sprint_results.csv",
        columns=(
            ColumnSpec("resultId", "INT"),
            ColumnSpec("raceId", "INT"),
            ColumnSpec("driverId", "INT"),
            ColumnSpec("constructorId", "INT"),
            ColumnSpec("number", "INT", nullable=True),
            ColumnSpec("grid", "INT", nullable=True),
            ColumnSpec("position", "INT", nullable=True),
            ColumnSpec("positionText", "VARCHAR(10)"),
            ColumnSpec("positionOrder", "INT"),
            ColumnSpec("points", "DECIMAL(6, 2)"),
            ColumnSpec("laps", "INT"),
            ColumnSpec("time", "VARCHAR(20)", nullable=True),
            ColumnSpec("milliseconds", "BIGINT", nullable=True),
            ColumnSpec("fastestLap", "INT", nullable=True),
            ColumnSpec("fastestLapTime", "VARCHAR(20)", nullable=True),
            ColumnSpec("statusId", "INT", nullable=True),
            ColumnSpec("rank", "INT", nullable=True),
        ),
        primary_key=("resultId",),
        foreign_keys=(
            ForeignKeySpec("raceId", "races", "raceId"),
            ForeignKeySpec("driverId", "drivers", "driverId"),
            ForeignKeySpec("constructorId", "constructors", "constructorId"),
            ForeignKeySpec("statusId", "status", "statusId"),
        ),
        optional=True,
    ),
)

RACE_CHILD_TABLES = (
    "results",
    "qualifying",
    "pit_stops",
    "driver_standings",
    "constructor_standings",
    "constructor_results",
    "sprint_results",
)

LAP_TIMES_SPEC = TableSpec(
    name="LapTimes",
    csv_file="lap_times.csv",
    columns=(
        ColumnSpec("raceId", "INT"),
        ColumnSpec("driverId", "INT"),
        ColumnSpec("lap", "INT"),
        ColumnSpec("position", "INT"),
        ColumnSpec("time", "VARCHAR(20)"),
        ColumnSpec("milliseconds", "BIGINT"),
    ),
    primary_key=("raceId", "driverId", "lap"),
    foreign_keys=(
        ForeignKeySpec("raceId", "races", "raceId"),
        ForeignKeySpec("driverId", "drivers", "driverId"),
    ),
)


# =============================================================================
# Module 2: CSV Loading & File Filtering
# =============================================================================


def load_raw_tables(
    raw_dir: Path,
    specs: tuple[TableSpec, ...],
) -> tuple[list[TableSpec], dict[str, pd.DataFrame]]:
    active_specs: list[TableSpec] = []
    tables: dict[str, pd.DataFrame] = {}

    for spec in specs:
        if spec.csv_file in EXCLUDED_CSV_FILES:
            continue

        csv_path = raw_dir / spec.csv_file
        if not csv_path.exists():
            if spec.optional:
                continue
            raise FileNotFoundError(f"Required dataset file not found: {csv_path}")

        df = pd.read_csv(
            csv_path,
            na_values=["\\N"],
            keep_default_na=False,
            encoding="utf-8",
        )

        expected_cols = [col.name for col in spec.columns]
        if list(df.columns) != expected_cols:
            raise ValueError(
                f"Header mismatch in {spec.csv_file}: "
                f"expected {expected_cols}, got {list(df.columns)}"
            )

        active_specs.append(spec)
        tables[spec.name] = df

    return active_specs, tables


# =============================================================================
# Module 3: 2006+ Cascading Filter & Parent Lookup Pruning
# =============================================================================


def collect_referenced_ids(
    tables: dict[str, pd.DataFrame],
    table_names: tuple[str, ...],
    column_name: str,
) -> set[int]:
    referenced: set[int] = set()
    for name in table_names:
        if name in tables and column_name in tables[name].columns:
            ids = pd.to_numeric(tables[name][column_name], errors="raise").dropna()
            referenced.update(ids.astype("int64").tolist())
    return referenced


def filter_dataset_from_year(
    tables: dict[str, pd.DataFrame],
    active_specs: list[TableSpec],
    min_year: int,
) -> dict[str, pd.DataFrame]:
    filtered: dict[str, pd.DataFrame] = {}

    races_df = tables["races"]
    races_filtered = races_df[races_df["year"] >= min_year].copy()
    filtered["races"] = races_filtered

    valid_race_ids = set(races_filtered["raceId"].tolist())
    valid_years = set(races_filtered["year"].tolist())
    valid_circuit_ids = set(races_filtered["circuitId"].tolist())

    active_children = tuple(name for name in RACE_CHILD_TABLES if name in tables)
    for child_name in active_children:
        child_df = tables[child_name]
        filtered[child_name] = child_df[child_df["raceId"].isin(valid_race_ids)].copy()

    referenced_driver_ids = collect_referenced_ids(filtered, active_children, "driverId")
    referenced_constructor_ids = collect_referenced_ids(
        filtered, active_children, "constructorId"
    )

    filtered["seasons"] = tables["seasons"][
        tables["seasons"]["year"].isin(valid_years)
    ].copy()
    filtered["circuits"] = tables["circuits"][
        tables["circuits"]["circuitId"].isin(valid_circuit_ids)
    ].copy()
    filtered["drivers"] = tables["drivers"][
        tables["drivers"]["driverId"].isin(referenced_driver_ids)
    ].copy()
    filtered["constructors"] = tables["constructors"][
        tables["constructors"]["constructorId"].isin(referenced_constructor_ids)
    ].copy()
    filtered["status"] = tables["status"].copy()

    for spec in active_specs:
        filtered[spec.name] = (
            filtered[spec.name]
            .sort_values(by=list(spec.primary_key))
            .reset_index(drop=True)
        )

    return filtered


# =============================================================================
# Module 4: Data Cleaning & Plain-ASCII Transliteration
# =============================================================================


def to_plain_ascii(text: str) -> str:
    if text.isascii():
        return text
    pre_mapped = text.translate(ASCII_PRE_MAP)
    decomposed = unicodedata.normalize("NFKD", pre_mapped)
    stripped = "".join(
        ch for ch in decomposed if unicodedata.category(ch) != "Mn"
    )
    if not stripped.isascii():
        remaining = sorted({f"U+{ord(ch):04X} ({ch})" for ch in stripped if ord(ch) > 127})
        raise ValueError(
            f"Unmapped non-ASCII characters in {text!r}: {', '.join(remaining)}"
        )
    return stripped


def clean_and_normalize_tables(
    tables: dict[str, pd.DataFrame],
    active_specs: list[TableSpec],
) -> tuple[dict[str, pd.DataFrame], dict[str, list[tuple[str, str]]]]:
    cleaned: dict[str, pd.DataFrame] = {}

    for spec in active_specs:
        df = tables[spec.name].copy()

        for col in spec.columns:
            col_name = col.name
            base_type = col.sql_type.split("(")[0].upper()

            if base_type in ("INT", "BIGINT"):
                df[col_name] = pd.to_numeric(df[col_name], errors="raise").astype("Int64")
            elif base_type == "DECIMAL":
                df[col_name] = pd.to_numeric(df[col_name], errors="raise")
            elif base_type == "VARCHAR":
                converted_values = [
                    pd.NA if pd.isna(val) else to_plain_ascii(str(val))
                    for val in df[col_name]
                ]
                df[col_name] = pd.Series(converted_values, index=df.index, dtype="object")

        cleaned[spec.name] = df

    sample_conversions: dict[str, list[tuple[str, str]]] = {
        "drivers": [],
        "circuits": [],
    }

    raw_drivers = tables["drivers"]
    clean_drivers = cleaned["drivers"]
    for raw_row, clean_row in zip(
        raw_drivers[["forename", "surname"]].itertuples(index=False, name=None),
        clean_drivers[["forename", "surname"]].itertuples(index=False, name=None),
    ):
        before = f"{raw_row[0]} {raw_row[1]}"
        after = f"{clean_row[0]} {clean_row[1]}"
        if before != after:
            sample_conversions["drivers"].append((before, after))

    raw_circuits = tables["circuits"]
    clean_circuits = cleaned["circuits"]
    for raw_row, clean_row in zip(
        raw_circuits[["name", "location"]].itertuples(index=False, name=None),
        clean_circuits[["name", "location"]].itertuples(index=False, name=None),
    ):
        before = f"{raw_row[0]} ({raw_row[1]})"
        after = f"{clean_row[0]} ({clean_row[1]})"
        if before != after:
            sample_conversions["circuits"].append((before, after))

    return cleaned, sample_conversions


# =============================================================================
# Module 5: T-SQL DDL Generation (01_create_tables.sql)
# =============================================================================


def generate_create_tables_sql(
    active_specs: list[TableSpec],
    output_path: Path,
    header_comment: str = "-- Formula 1 (2006+) Azure SQL Database Schema",
    subtitle_comment: str = "-- Execute directly against the target empty Azure SQL database.",
) -> None:
    lines: list[str] = [
        header_comment,
        subtitle_comment,
        "",
    ]

    for spec in reversed(active_specs):
        lines.append(f"DROP TABLE IF EXISTS dbo.[{spec.name}];")
    lines.extend(["GO", ""])

    for spec in active_specs:
        lines.append(f"CREATE TABLE dbo.[{spec.name}] (")
        body_lines: list[str] = []

        for col in spec.columns:
            null_clause = "NULL" if col.nullable else "NOT NULL"
            body_lines.append(f"    [{col.name}] {col.sql_type} {null_clause}")

        pk_cols = ", ".join(f"[{col}]" for col in spec.primary_key)
        body_lines.append(f"    CONSTRAINT [PK_{spec.name}] PRIMARY KEY ({pk_cols})")

        for fk in spec.foreign_keys:
            fk_name = f"FK_{spec.name}_{fk.column}"
            body_lines.append(
                f"    CONSTRAINT [{fk_name}] FOREIGN KEY ([{fk.column}]) "
                f"REFERENCES dbo.[{fk.ref_table}] ([{fk.ref_column}])"
            )

        lines.append(",\n".join(body_lines))
        lines.extend([");", "GO", ""])

    output_path.write_text("\n".join(lines), encoding="utf-8", newline="\n")


# =============================================================================
# Module 6: Batched T-SQL DML Generation (02_insert_data.sql)
# =============================================================================


def format_sql_literal(value: object, sql_type: str) -> str:
    if pd.isna(value):
        return "NULL"

    base_type = sql_type.split("(")[0].upper()

    if base_type in ("INT", "BIGINT"):
        return str(int(value))

    if base_type == "DECIMAL":
        return format(Decimal(str(value)), "f")

    escaped = str(value).replace("'", "''")
    return f"'{escaped}'"


def generate_insert_data_sql(
    tables: dict[str, pd.DataFrame],
    active_specs: list[TableSpec],
    output_path: Path,
    batch_size: int = INSERT_BATCH_SIZE,
) -> None:
    with output_path.open("w", encoding="utf-8", newline="\n") as out:
        out.write("-- Formula 1 (2006+) Azure SQL Database Seed Data\n")
        out.write("-- Execute directly against the target Azure SQL database after 01_create_tables.sql.\n\n")
        out.write("SET NOCOUNT ON;\nGO\n\n")

        for spec in active_specs:
            df = tables[spec.name]
            if df.empty:
                continue

            col_names = [col.name for col in spec.columns]
            col_types = [col.sql_type for col in spec.columns]
            col_list_sql = ", ".join(f"[{name}]" for name in col_names)
            insert_header = f"INSERT INTO dbo.[{spec.name}] ({col_list_sql})\nVALUES\n"

            out.write(f"-- {spec.name} ({len(df):,} rows)\n")

            row_tuples: list[str] = []
            for row in df.itertuples(index=False, name=None):
                formatted_vals = [
                    format_sql_literal(val, col_type)
                    for val, col_type in zip(row, col_types)
                ]
                row_tuples.append(f"    ({', '.join(formatted_vals)})")

            for start in range(0, len(row_tuples), batch_size):
                batch = row_tuples[start : start + batch_size]
                out.write(insert_header)
                out.write(",\n".join(batch))
                out.write(";\nGO\n\n")


def load_and_clean_lap_times(
    raw_dir: Path,
    spec: TableSpec,
    valid_race_ids: set[int],
    exported_driver_ids: set[int],
) -> tuple[pd.DataFrame, list[int]]:
    csv_path = raw_dir / spec.csv_file
    if not csv_path.exists():
        raise FileNotFoundError(f"Required dataset file not found: {csv_path}")

    df = pd.read_csv(
        csv_path,
        na_values=["\\N"],
        keep_default_na=False,
        encoding="utf-8",
    )

    expected_cols = [col.name for col in spec.columns]
    if list(df.columns) != expected_cols:
        raise ValueError(
            f"Header mismatch in {spec.csv_file}: "
            f"expected {expected_cols}, got {list(df.columns)}"
        )

    filtered = df[df["raceId"].isin(valid_race_ids)].copy()

    for col in spec.columns:
        base_type = col.sql_type.split("(")[0].upper()
        if base_type in ("INT", "BIGINT"):
            filtered[col.name] = pd.to_numeric(
                filtered[col.name], errors="raise"
            ).astype("Int64")
        elif base_type == "VARCHAR":
            converted = [
                pd.NA if pd.isna(val) else to_plain_ascii(str(val))
                for val in filtered[col.name]
            ]
            filtered[col.name] = pd.Series(converted, index=filtered.index, dtype="object")

    filtered = filtered.sort_values(by=list(spec.primary_key)).reset_index(drop=True)

    lap_driver_ids = set(filtered["driverId"].dropna().tolist())
    missing_driver_ids = sorted(int(d) for d in (lap_driver_ids - exported_driver_ids))

    return filtered, missing_driver_ids


def generate_chunked_insert_sql(
    df: pd.DataFrame,
    spec: TableSpec,
    output_dir: Path,
    file_prefix: str,
    rows_per_file: int = LAP_TIMES_ROWS_PER_FILE,
    batch_size: int = LAP_TIMES_BATCH_SIZE,
) -> list[tuple[Path, int]]:
    for old_file in output_dir.glob(f"{file_prefix}*.sql"):
        old_file.unlink()

    if df.empty:
        return []

    total_rows = len(df)
    total_parts = (total_rows + rows_per_file - 1) // rows_per_file
    col_names = [col.name for col in spec.columns]
    col_types = [col.sql_type for col in spec.columns]
    col_list_sql = ", ".join(f"[{name}]" for name in col_names)
    insert_header = f"INSERT INTO dbo.[{spec.name}] ({col_list_sql})\nVALUES\n"

    part_files: list[tuple[Path, int]] = []

    for part_index, file_start in enumerate(range(0, total_rows, rows_per_file), start=1):
        chunk_df = df.iloc[file_start : file_start + rows_per_file]
        part_path = output_dir / f"{file_prefix}{part_index}.sql"
        part_row_count = len(chunk_df)

        with part_path.open("w", encoding="utf-8", newline="\n") as out:
            out.write(
                f"-- Formula 1 (2006+) {spec.name} Seed Data - "
                f"Part {part_index} of {total_parts} ({part_row_count:,} rows)\n"
            )
            out.write(
                "-- Execute directly against the target Azure SQL database "
                f"after {CREATE_LAPTIMES_SQL_PATH.name}.\n\n"
            )
            out.write("SET NOCOUNT ON;\nGO\n\n")

            batch_rows: list[str] = []
            for row in chunk_df.itertuples(index=False, name=None):
                formatted_vals = [
                    format_sql_literal(val, col_type)
                    for val, col_type in zip(row, col_types)
                ]
                batch_rows.append(f"    ({', '.join(formatted_vals)})")

                if len(batch_rows) == batch_size:
                    out.write(insert_header)
                    out.write(",\n".join(batch_rows))
                    out.write(";\nGO\n\n")
                    batch_rows.clear()

            if batch_rows:
                out.write(insert_header)
                out.write(",\n".join(batch_rows))
                out.write(";\nGO\n\n")

        part_files.append((part_path, part_row_count))

    return part_files


# =============================================================================
# Module 7: Integrity Checks & Verification Baseline Report
# =============================================================================


def count_non_ascii_characters(tables: dict[str, pd.DataFrame]) -> int:
    total = 0
    for df in tables.values():
        for col in df.columns:
            for val in df[col]:
                if not pd.isna(val) and isinstance(val, str) and not val.isascii():
                    total += sum(1 for ch in val if ord(ch) > 127)
    return total


def validate_constraints(
    tables: dict[str, pd.DataFrame],
    active_specs: list[TableSpec],
) -> None:
    varchar_pattern = re.compile(r"^VARCHAR\((\d+)\)$", re.IGNORECASE)

    for spec in active_specs:
        df = tables[spec.name]

        duplicate_pks = int(df.duplicated(subset=list(spec.primary_key)).sum())
        if duplicate_pks > 0:
            raise ValueError(f"Primary key violation in {spec.name}: {duplicate_pks} duplicates")

        for col in spec.columns:
            if not col.nullable and df[col.name].isna().any():
                raise ValueError(f"NOT NULL violation in {spec.name}.{col.name}")

            match = varchar_pattern.match(col.sql_type)
            if match:
                max_allowed = int(match.group(1))
                non_null = df[col.name].dropna().astype(str)
                if not non_null.empty:
                    actual_max = int(non_null.str.len().max())
                    if actual_max > max_allowed:
                        raise ValueError(
                            f"VARCHAR overflow in {spec.name}.{col.name}: "
                            f"max={actual_max} exceeds VARCHAR({max_allowed})"
                        )

        for fk in spec.foreign_keys:
            parent_ids = set(tables[fk.ref_table][fk.ref_column].dropna().tolist())
            child_ids = set(df[fk.column].dropna().tolist())
            orphans = child_ids - parent_ids
            if orphans:
                raise ValueError(
                    f"Foreign key violation in {spec.name}.{fk.column} -> "
                    f"{fk.ref_table}.{fk.ref_column}: {len(orphans)} orphan IDs"
                )


def print_verification_baseline(
    tables: dict[str, pd.DataFrame],
    active_specs: list[TableSpec],
    sample_conversions: dict[str, list[tuple[str, str]]],
) -> None:
    non_ascii_count = count_non_ascii_characters(tables)
    if non_ascii_count != 0:
        raise ValueError(f"Expected 0 non-ASCII characters, found {non_ascii_count}")

    seasons_df = tables["seasons"]
    results_df = tables["results"]

    min_year = int(seasons_df["year"].min())
    max_year = int(seasons_df["year"].max())
    points_sum = sum(Decimal(str(v)) for v in results_df["points"].dropna())
    ms_series = results_df["milliseconds"].dropna()
    ms_non_null_count = int(ms_series.count())
    ms_sum = int(ms_series.sum())

    print("=" * 68)
    print("FORMULA 1 (2006+) T-SQL EXPORT - INTEGRITY VERIFICATION BASELINE")
    print("=" * 68)
    print(f"Generated DDL : {CREATE_TABLES_SQL_PATH.name}")
    print(f"Generated DML : {INSERT_DATA_SQL_PATH.name}")
    print()

    print("Row Counts by Table (parent-first load order):")
    total_rows = 0
    for spec in active_specs:
        count = len(tables[spec.name])
        total_rows += count
        print(f"  {spec.name:<24s} {count:>8,}")
    print(f"  {'-' * 33}")
    print(f"  {'TOTAL':<24s} {total_rows:>8,}")
    print()

    print("Key Metric Baselines (compare in Azure SQL after loading):")
    print(f"  Season Year Range                : {min_year} - {max_year}")
    print(f"  SUM(results.points)              : {points_sum:.2f}")
    print(f"  COUNT(results.milliseconds)      : {ms_non_null_count:,}")
    print(f"  SUM(results.milliseconds)        : {ms_sum:,}")
    print()

    print("Plain-ASCII Verification:")
    print(f"  Remaining Non-ASCII Characters   : {non_ascii_count}")
    print("  Sample Converted Driver Names:")
    for before, after in sample_conversions["drivers"][:6]:
        print(f"    {before} -> {after}")
    print("  Sample Converted Circuit Names (Locations):")
    for before, after in sample_conversions["circuits"][:6]:
        print(f"    {before} -> {after}")
    print("=" * 68)


def print_laptimes_baseline(
    lap_times_df: pd.DataFrame,
    missing_driver_ids: list[int],
    part_files: list[tuple[Path, int]],
) -> None:
    non_ascii_count = count_non_ascii_characters({LAP_TIMES_SPEC.name: lap_times_df})
    if non_ascii_count != 0:
        raise ValueError(
            f"Expected 0 non-ASCII characters in {LAP_TIMES_SPEC.name}, found {non_ascii_count}"
        )

    min_lap = int(lap_times_df["lap"].min())
    max_lap = int(lap_times_df["lap"].max())
    ms_series = lap_times_df["milliseconds"].dropna()
    ms_non_null_count = int(ms_series.count())
    ms_sum = int(ms_series.sum())

    print()
    print("=" * 68)
    print("FORMULA 1 (2006+) LAPTIMES EXPORT - INTEGRITY VERIFICATION BASELINE")
    print("=" * 68)
    print(f"Generated DDL : {CREATE_LAPTIMES_SQL_PATH.name}")
    print(f"Generated DML : {len(part_files)} chunked files ({LAP_TIMES_BATCH_SIZE:,} rows/batch)")
    for path, count in part_files:
        size_mb = path.stat().st_size / (1024 * 1024)
        print(f"  {path.name:<32s} {count:>9,} rows ({size_mb:4.2f} MB)")
    print()

    print("LapTimes Metric Baselines (compare in Azure SQL after loading):")
    print(f"  LapTimes Row Count               : {len(lap_times_df):,}")
    print(f"  Lap Range (MIN - MAX)            : {min_lap} - {max_lap}")
    print(f"  COUNT(LapTimes.milliseconds)     : {ms_non_null_count:,}")
    print(f"  SUM(LapTimes.milliseconds)       : {ms_sum:,}")
    print(f"  Remaining Non-ASCII Characters   : {non_ascii_count}")
    if missing_driver_ids:
        print(f"  WARNING - Missing driverIds      : {missing_driver_ids}")
    else:
        print("  Missing driverIds vs drivers     : 0 (all driverIds exist in drivers)")
    print("=" * 68)


# =============================================================================
# Module 8: Main Execution Pipeline
# =============================================================================


def main() -> None:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")

    active_specs, raw_tables = load_raw_tables(RAW_DATA_DIR, TABLE_SPECS)
    filtered_tables = filter_dataset_from_year(raw_tables, active_specs, MIN_SEASON_YEAR)
    cleaned_tables, sample_conversions = clean_and_normalize_tables(
        filtered_tables, active_specs
    )
    validate_constraints(cleaned_tables, active_specs)
    generate_create_tables_sql(active_specs, CREATE_TABLES_SQL_PATH)
    generate_insert_data_sql(cleaned_tables, active_specs, INSERT_DATA_SQL_PATH)
    print_verification_baseline(cleaned_tables, active_specs, sample_conversions)

    valid_race_ids = set(cleaned_tables["races"]["raceId"].tolist())
    exported_driver_ids = set(cleaned_tables["drivers"]["driverId"].tolist())
    lap_times_df, missing_driver_ids = load_and_clean_lap_times(
        RAW_DATA_DIR, LAP_TIMES_SPEC, valid_race_ids, exported_driver_ids
    )

    if missing_driver_ids:
        print(
            f"WARNING: {len(missing_driver_ids)} driverId(s) in LapTimes are missing "
            f"from drivers and must be added before loading: {missing_driver_ids}"
        )

    validate_constraints(
        {**cleaned_tables, LAP_TIMES_SPEC.name: lap_times_df},
        [LAP_TIMES_SPEC],
    )
    generate_create_tables_sql(
        [LAP_TIMES_SPEC],
        CREATE_LAPTIMES_SQL_PATH,
        header_comment="-- Formula 1 (2006+) LapTimes Table Schema",
        subtitle_comment="-- Execute directly against the target Azure SQL database after 01_create_tables.sql and 02_insert_data.sql.",
    )
    part_files = generate_chunked_insert_sql(
        lap_times_df,
        LAP_TIMES_SPEC,
        OUTPUT_DIR,
        INSERT_LAPTIMES_PREFIX,
    )
    print_laptimes_baseline(lap_times_df, missing_driver_ids, part_files)


if __name__ == "__main__":
    main()
