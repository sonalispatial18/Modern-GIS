#!/usr/bin/env bash
# process_catrare_t5.sh
# ---------------------------------------------------------------------------
# Downloads Deutscher Wetterdienst (DWD) CatRaRE heavy-rainfall event data for Germany.
# This extracts the file geodatabases and creates annual csv(s), 
# point GeoParquet(s), and polygon GeoParquet(s); outputs for each year in data using ogr2ogr.
#
# Source/Inputs:
#   DWD CatRaRE v2021.01, 2001–2020
#   T5 = events exceeding a 5-year return-period threshold

# Outputs:
#   data/raw/CatRaRE_2001_2020_T5_Eta_v2021_01.csv
#   data/processed/catrare_t5_events_2001_2020.parquet
#
# Prerequisites:
#   curl, GDAL/OGR
#
# Usage:
#   bash process_catrare_t5.sh
# ---------------------------------------------------------------------------

set -euo pipefail 

# --- Configuration --------------------------------------------------------

DATA_DIR="./data"
RAW_DIR="${DATA_DIR}/raw"
PROCESSED_DIR="${DATA_DIR}/processed"

VERSION="v2021.01"
CATALOGUE="T5"  #W3 if you want to process the W3 catalogue instead of T5

BASE_URL="https://opendata.dwd.de/climate_environment/CDC/event_catalogues/germany/precipitation/CatRaRE_${VERSION}/data"

# --- Check dependencies ---------------------------------------------------

for CMD in curl unzip ogrinfo ogr2ogr; do
    command -v "$CMD" >/dev/null 2>&1 || {
        echo "ERROR: Required command not found: $CMD"
        exit 1
    }
done

# --- Dataset names --------------------------------------------

CSV_FILE="CatRaRE_2001_2020_${CATALOGUE}_Eta_v2021_01.csv"
CSV_URL="${BASE_URL}/${CSV_FILE}"

CSV_PATH="${RAW_DIR}/${CSV_FILE}"

#   To export data for each year
START_YEAR=2001
END_YEAR=2020
TIME_COL="Start_Time"

# Coordinate columns identified from the CatRaRE field description
X_COL="x_RRmaxPRJ"
Y_COL="y_RRmaxPRJ"

# DWD RADOLAN native polar stereographic projection.
# This is the CRS of x_RRmaxPRJ and y_RRmaxPRJ.
RADOLAN_SRS="+proj=stere +lat_0=90 +lat_ts=60 +lon_0=10 +a=6370040 +b=6370040 +units=m +no_defs"


# --- Create output directories --------------------------------------------
mkdir -p "$RAW_DIR" "$PROCESSED_DIR"

echo "📁 Raw data directory: $RAW_DIR"
echo "📁 Processed data directory: $PROCESSED_DIR"

# --- Download CSV ---------------------------------------------------------
if [[ -f "$CSV_PATH" ]]; then
    echo "⏭️  CSV already exists: $CSV_PATH"
else
    echo "⬇️  Downloading source CSV..."
    curl --fail --location --retry 3 --progress-bar \
        --output "$CSV_PATH" \
        "$CSV_URL"
fi

# --- Basic CSV info fetch ------------------------------------------------
TOTAL_LINES=$(wc -l < "$CSV_PATH")
ROW_COUNT=$((TOTAL_LINES - 1))
HEADER=$(head -n 1 "$CSV_PATH" | tr -d '\r')

echo ""
echo "📊 Source CSV: ${ROW_COUNT} events"
echo ""
echo "📋 Available columns:"
printf '%s\n' "$HEADER" | tr ';,' '\n' | nl -ba

# Check that expected geometry fields are actually present
if ! printf '%s\n' "$HEADER" | tr ';,' '\n' | grep -Fxq "$X_COL"; then
    echo "ERROR: X-coordinate column not found: $X_COL"
    exit 1
fi

if ! printf '%s\n' "$HEADER" | tr ';,' '\n' | grep -Fxq "$Y_COL"; then
    echo "ERROR: Y-coordinate column not found: $Y_COL"
    exit 1
fi

echo ""
echo "📍 Geometry fields identified:"
echo "   X coordinate: $X_COL"
echo "   Y coordinate: $Y_COL"
echo "   Source CRS: DWD RADOLAN polar stereographic projection"

# ---Convert CSV to GeoParquet by year -------------------------------------------------

echo ""
echo "Creating one GeoParquet file per year..."

for YEAR in $(seq "$START_YEAR" "$END_YEAR"); do
    NEXT_YEAR=$((YEAR + 1))

    YEAR_PARQUET="${PROCESSED_DIR}/catrare_t5_events_${YEAR}.parquet"

    # Start_Time format: YYYYMMDDhhmm
    YEAR_FILTER="${TIME_COL} >= ${YEAR}01010000 AND ${TIME_COL} < ${NEXT_YEAR}01010000"

    echo ""
    echo "------------------------------------------------------------"
    echo "Processing ${YEAR}"
    echo "Filter: ${YEAR_FILTER}"

    rm -f "$YEAR_PARQUET"

ogr2ogr \
        -f "Parquet" \
        "$YEAR_PARQUET" \
        "$CSV_PATH" \
        -oo AUTODETECT_TYPE=YES \
        -oo X_POSSIBLE_NAMES="$X_COL" \
        -oo Y_POSSIBLE_NAMES="$Y_COL" \
        -s_srs "$RADOLAN_SRS" \
        -t_srs EPSG:4326 \
        -where "$YEAR_FILTER"

    if [[ -f "$YEAR_PARQUET" ]]; then
        FILE_SIZE=$(wc -c < "$YEAR_PARQUET")
        echo "✅ Created: $YEAR_PARQUET (${FILE_SIZE} bytes)"
    else
        echo "⚠️ No GeoParquet created for ${YEAR}."
    fi
done
