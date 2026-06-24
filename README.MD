# DWD CatRaRE Heavy-Rainfall Pipeline

A Bash-based geospatial data pipeline that downloads the Deutscher Wetterdienst (DWD) CatRaRE T5 heavy-precipitation event catalogue for Germany, identifies its coordinate fields, and exports one spatial GeoParquet file for each year from 2001 to 2020.

The outputs can be used directly in QGIS, DuckDB, GeoPandas, or other tools that support GeoParquet.

## What it does

`process_catrare_t5.sh`:

1. Downloads the official CatRaRE T5 CSV catalogue from DWD.
2. Inspects and prints the available CSV fields.
3. Verifies the projected coordinate columns:

   * `x_RRmaxPRJ`
   * `y_RRmaxPRJ`
4. Assigns the DWD RADOLAN polar stereographic coordinate reference system.
5. Reprojects event locations to WGS 84 (`EPSG:4326`).
6. Filters events by `Start_Time`.
7. Creates one GeoParquet file for each year between 2001 and 2020.

## The data

* **Source:** Deutscher Wetterdienst (DWD), CatRaRE v2021.01
* **Coverage:** Germany, January 2001 to December 2020
* **Catalogue:** T5 — heavy precipitation events exceeding a five-year return-period threshold
* **Spatial unit:** rainfall-event maximum location
* **Original data format:** CSV
* **Output format:** GeoParquet, point geometries in `EPSG:4326`

CatRaRE contains spatially and temporally independent heavy-rainfall events derived from DWD's RADKLIM radar-based precipitation dataset. Each event includes timing, duration, precipitation and extremity measures, as well as the projected coordinates of the rainfall maximum.

## Output structure

```text
data/
├── raw/
│   └── CatRaRE_2001_2020_T5_Eta_v2021_01.csv
│
└── processed/
    ├── catrare_t5_events_2001.parquet
    ├── catrare_t5_events_2002.parquet
    ├── ...
    └── catrare_t5_events_2020.parquet
```

Each GeoParquet file contains the heavy-rainfall events whose `Start_Time` falls within that calendar year.

## Requirements

* Bash
* `curl`
* GDAL with `ogr2ogr` and GeoParquet/Parquet support

Check that GDAL is available:

```bash
ogr2ogr --version
ogrinfo --formats | grep -i Parquet
```

## How to run

Clone this repository and run:

```bash
git clone https://github.com/{your-username}/dwd-catrare-pipeline.git
cd dwd-catrare-pipeline

bash process_catrare_t5.sh
```

The script downloads the CSV only if it is not already present in `data/raw/`.

## Configuration

Change these variables near the top of `process_catrare_t5.sh` to adjust the time period:

```bash
START_YEAR=2001
END_YEAR=2020
```

The current source release only covers 2001–2020.

To use DWD's warning-level catalogue instead, change:

```bash
CATALOGUE="T5"
```

to:

```bash
CATALOGUE="W3"
```

## Open in QGIS

In QGIS:

1. Select **Layer → Add Layer → Add Vector Layer**.
2. Browse to a file in `data/processed/`.
3. Open, for example, `catrare_t5_events_2020.parquet`.

The result is a point layer showing the location of the rainfall maximum for each event.

## What I learned

This project helped me practice building a reproducible geospatial pipeline with Bash and GDAL rather than manually downloading and processing data in a GIS interface.

A key part was checking the source metadata before spatial conversion. The coordinate fields in the CSV are not longitude and latitude; they are supplied in DWD's RADOLAN polar stereographic projection. Assigning the correct source CRS before transforming to `EPSG:4326` was therefore essential for placing events correctly on a map.

I also learned how a multi-year event catalogue can be partitioned into separate annual GeoParquet files using an attribute filter in `ogr2ogr`. This creates smaller, analysis-ready files while preserving the original raw dataset.

## Citation

Please cite the original dataset when using its data:

> Lengfeld, Katharina; Walawender, Ewelina; Winterrath, Tanja; Weigl, Elmar; Becker, Andreas (2021): Heavy precipitation events Version 2021.01 exceeding return period of 5 years from RADKLIM-RW Version 2017.002. Deutscher Wetterdienst. DOI: 10.5676/DWD/CatRaRE_T5_Eta_v2021.01

## Stack

* Bash
* curl
* GDAL / ogr2ogr
* GeoParquet
* DWD Open Data
