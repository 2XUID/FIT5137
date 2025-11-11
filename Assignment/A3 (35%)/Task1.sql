-- CREATE SCHEMA IF NOT EXISTS ptv;
-- SET search_path = ptv, public;

-- agency
DROP TABLE IF EXISTS ptv.agency;
CREATE TABLE ptv.agency(
  agency_id      numeric,
  agency_name    varchar,
  agency_url     varchar,
  agency_timezone varchar,
  agency_lang    varchar
);
COPY ptv.agency        FROM '/data/adata/gtfs/agency.txt'        WITH (FORMAT csv, HEADER true, DELIMITER ',');


-- routes
DROP TABLE IF EXISTS ptv.routes;
CREATE TABLE ptv.routes(
  route_id         varchar,
  agency_id        numeric,
  route_short_name varchar,
  route_long_name  varchar,
  route_type       numeric,
  route_color      varchar,
  route_text_color varchar
);
COPY ptv.routes FROM
'/data/adata/gtfs/routes.txt'
WITH (FORMAT csv, HEADER true, DELIMITER ',');

-- calendar
DROP TABLE IF EXISTS ptv.calendar;
CREATE TABLE ptv.calendar(
  service_id varchar,
  monday     numeric,
  tuesday    numeric,
  wednesday  numeric,
  thursday   numeric,
  friday     numeric,
  saturday   numeric,
  sunday     numeric,
  start_date date,
  end_date   date
);
COPY ptv.calendar FROM
'/data/adata/gtfs/calendar.txt'
WITH (FORMAT csv, HEADER true, DELIMITER ',');

-- calendar_dates
DROP TABLE IF EXISTS ptv.calendar_dates;
CREATE TABLE ptv.calendar_dates(
  service_id    varchar,
  date          date,
  exception_type numeric
);
COPY ptv.calendar_dates FROM
'/data/adata/gtfs/calendar_dates.txt'
WITH (FORMAT csv, HEADER true, DELIMITER ',');

-- shapes
DROP TABLE IF EXISTS ptv.shapes;
CREATE TABLE ptv.shapes(
  shape_id            varchar,
  shape_pt_lat        float,
  shape_pt_lon        float,
  shape_pt_sequence   numeric,
  shape_dist_traveled float
);
COPY ptv.shapes FROM
'/data/adata/gtfs/shapes.txt'
WITH (FORMAT csv, HEADER true, DELIMITER ',');

-- stops
DROP TABLE IF EXISTS ptv.stops;
CREATE TABLE ptv.stops(
  stop_id   varchar,
  stop_name varchar,
  stop_lat  float,
  stop_lon  float
);
COPY ptv.stops FROM
'/data/adata/gtfs/stops.txt'
WITH (FORMAT csv, HEADER true, DELIMITER ',');

-- trips
DROP TABLE IF EXISTS ptv.trips;
CREATE TABLE ptv.trips(
  route_id      varchar,
  service_id    varchar,
  trip_id       varchar,
  shape_id      varchar,
  trip_headsign varchar,
  direction_id  numeric
);
COPY ptv.trips FROM
'/data/adata/gtfs/trips.txt'
WITH (FORMAT csv, HEADER true, DELIMITER ',');

-- stop_times
DROP TABLE IF EXISTS ptv.stop_times;
CREATE TABLE ptv.stop_times(
  trip_id              varchar,
  arrival_time         varchar,
  departure_time       varchar,
  stop_id              varchar,
  stop_sequence        numeric,
  stop_headsign        varchar,
  pickup_type          numeric,
  drop_off_type        numeric,
  shape_dist_traveled  varchar
);
COPY ptv.stop_times FROM
'/data/adata/gtfs/stop_times.txt'
WITH (FORMAT csv, HEADER true, DELIMITER ',');


-- LGA_2021
DROP TABLE IF EXISTS ptv.lga2021;
CREATE TABLE ptv.lga2021(
  mb_code_2021      varchar,
  lga_code_2021     varchar,
  lga_name_2021     varchar,
  state_code_2021   varchar,
  state_name_2021   varchar,
  aus_code_2021     varchar,
  aus_name_2021     varchar,
  area_albers_sqkm  float,
  asgs_loci_uri_2021 varchar
);
COPY ptv.lga2021 FROM '/data/adata/LGA_2021_AUST.csv'
WITH (FORMAT csv, HEADER true, DELIMITER ',');

-- SAL_2021
DROP TABLE IF EXISTS ptv.sal2021;
CREATE TABLE ptv.sal2021(
  mb_code_2021      varchar,
  sal_code_2021     varchar,
  sal_name_2021     varchar,
  state_code_2021   varchar,
  state_name_2021   varchar,
  aus_code_2021     varchar,
  aus_name_2021     varchar,
  area_albers_sqkm  float,
  asgs_loci_uri_2021 varchar
);
COPY ptv.sal2021 FROM '/data/adata/SAL_2021_AUST.csv'
WITH (FORMAT csv, HEADER true, DELIMITER ',');


WITH tbl AS (
  SELECT table_schema, table_name
  FROM information_schema.tables
  WHERE table_schema = 'ptv' AND table_type = 'BASE TABLE'
)
SELECT table_schema, table_name,
       (xpath('/row/c/text()',
              query_to_xml(format('select count(*) as c from %I.%I', table_schema, table_name),
                           FALSE, TRUE, '')))[1]::text::int AS rows_n
FROM tbl
ORDER BY table_name;
