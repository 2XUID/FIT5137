DROP TABLE IF EXISTS ptv.mb2021_mel;

CREATE TABLE ptv.mb2021_mel AS
SELECT *
FROM ptv.mb2021
WHERE lower(gcc_name21) = lower('Greater Melbourne');

ALTER TABLE ptv.stops
  ADD COLUMN IF NOT EXISTS geom geometry(Point, 7844);

UPDATE ptv.stops
SET geom = ST_SetSRID(ST_MakePoint(stop_lon, stop_lat), 7844);


CREATE INDEX IF NOT EXISTS idx_stops_geom
  ON ptv.stops USING GIST (geom);

DROP TABLE IF EXISTS ptv.stops_routes_mel;

CREATE TABLE ptv.stops_routes_mel AS
SELECT DISTINCT
  s.stop_id,
  s.stop_name,
  s.stop_lat,
  s.stop_lon,
  s.geom,                               
  r.route_id,
  r.route_short_name AS route_number,   
  r.route_long_name  AS route_name,     
  r.route_type       AS vehicle_type    
FROM ptv.stops        AS s
JOIN ptv.stop_times   AS st ON st.stop_id = s.stop_id
JOIN ptv.trips        AS t  ON t.trip_id = st.trip_id
JOIN ptv.routes       AS r  ON r.route_id = t.route_id
JOIN ptv.mb2021_mel   AS m  ON ST_Intersects(s.geom, m.wkb_geometry)
WHERE r.route_type = 3;         



-- Focus
SELECT count(*) 
FROM ptv.stops_routes_mel;

SELECT count(distinct(stop_id)) AS unique_stops
FROM ptv.stops_routes_mel;

SELECT
  TRIM(mb_cat21)              AS mb_cat21,
  COUNT(*)                    AS mesh_blocks,
  ROUND(SUM(areasqkm21)::numeric, 3) AS area_sqkm
FROM ptv.mb2021_mel
GROUP BY TRIM(mb_cat21)
ORDER BY mesh_blocks DESC;

SELECT ROUND(COUNT(*)::numeric / COUNT(DISTINCT stop_id), 2) AS avg_routes_per_stop
FROM ptv.stops_routes_mel;

-- residentail analysis
DROP TABLE IF EXISTS ptv.mb2021_res_mel;
CREATE TABLE ptv.mb2021_res_mel AS
SELECT *
FROM ptv.mb2021_mel
WHERE TRIM(mb_cat21) = 'Residential';

DROP TABLE IF EXISTS ptv.bus_stops_mel;
CREATE TABLE ptv.bus_stops_mel AS
SELECT DISTINCT
  stop_id, stop_name, stop_lat, stop_lon, geom
FROM ptv.stops_routes_mel;

CREATE INDEX IF NOT EXISTS idx_bus_stops_geom
  ON ptv.bus_stops_mel USING GIST (geom);

DROP TABLE IF EXISTS ptv.res_access_mb;
CREATE TABLE ptv.res_access_mb AS
SELECT
  m.ogc_fid,
  m.areasqkm21,
  m.wkb_geometry,

  COUNT(DISTINCT s.stop_id)                                AS stop_cnt,
  COUNT(sr.*)                                              AS stop_route_pairs,
  ROUND(
    CASE WHEN COUNT(DISTINCT s.stop_id) = 0
         THEN 0
         ELSE COUNT(sr.*)::numeric / COUNT(DISTINCT s.stop_id)
    END, 2)                                                AS lines_per_stop,
  ROUND(
    CASE WHEN NULLIF(m.areasqkm21,0) IS NULL
         THEN 0
         ELSE COUNT(DISTINCT s.stop_id)::numeric / m.areasqkm21
    END, 3)                                                AS stops_per_km2,
  CASE WHEN COUNT(DISTINCT s.stop_id) > 0 THEN TRUE ELSE FALSE END AS is_served
FROM ptv.mb2021_res_mel m
LEFT JOIN ptv.bus_stops_mel     s  ON ST_Intersects(s.geom,  m.wkb_geometry)
LEFT JOIN ptv.stops_routes_mel  sr ON sr.stop_id = s.stop_id
GROUP BY m.ogc_fid, m.areasqkm21, m.wkb_geometry;


SELECT
  SUM(CASE WHEN is_served THEN 1 ELSE 0 END) AS blocks_served,
  COUNT(*)                                   AS blocks_total,
  ROUND(SUM(CASE WHEN is_served THEN 1 ELSE 0 END)::numeric / COUNT(*) * 100, 1) AS pct_blocks_served,
  ROUND(SUM(CASE WHEN is_served THEN areasqkm21 ELSE 0 END)::numeric / SUM(areasqkm21) * 100, 1) AS pct_area_served
FROM ptv.res_access_mb;

SELECT
  ROUND(SUM(stop_cnt)::numeric / NULLIF(SUM(areasqkm21),0), 3) AS avg_stops_per_km2_citywide,
  ROUND(AVG(lines_per_stop)::numeric, 2)                        AS avg_lines_per_stop_citywide
FROM ptv.res_access_mb;


WITH base AS (
  SELECT ogc_fid, areasqkm21, stops_per_km2
  FROM ptv.res_access_mb
  WHERE stops_per_km2 IS NOT NULL
),
q AS (
  SELECT
    ogc_fid,
    areasqkm21,
    stops_per_km2,
    NTILE(5) OVER (ORDER BY stops_per_km2) AS qtile
  FROM base
)
SELECT
  qtile,
  COUNT(*)                          AS blocks,
  ROUND(AVG(stops_per_km2)::numeric, 2) AS avg_stops_per_km2,
  ROUND(SUM(areasqkm21)::numeric, 1)    AS area_sqkm
FROM q
GROUP BY qtile
ORDER BY qtile;

