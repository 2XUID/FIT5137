WITH bus_stops AS (
  SELECT DISTINCT stop_id, geom
  FROM ptv.stops_routes_mel
),
stop_mb AS (
  SELECT s.stop_id, m.ogc_fid, m.mb_code21
  FROM bus_stops s
  JOIN ptv.mb2021_res_mel m
    ON ST_Intersects(s.geom, m.wkb_geometry)
),
stop_sal AS (
  SELECT sa.sal_name_2021 AS suburb_name, x.stop_id
  FROM stop_mb x
  JOIN ptv.sal2021 sa
    ON sa.mb_code_2021 = x.mb_code21
)
SELECT suburb_name,
       COUNT(DISTINCT stop_id) AS total_bus_stops
FROM stop_sal
GROUP BY suburb_name
ORDER BY total_bus_stops DESC;


WITH suburb_counts AS (
  WITH bus_stops AS (
    SELECT DISTINCT stop_id, geom FROM ptv.stops_routes_mel
  ),
  stop_mb AS (
    SELECT s.stop_id, m.mb_code21
    FROM bus_stops s
    JOIN ptv.mb2021_res_mel m
      ON s.geom && m.wkb_geometry
     AND ST_Intersects(s.geom, m.wkb_geometry)
  ),
  stop_sal AS (
    SELECT sa.sal_name_2021 AS suburb_name, x.stop_id
    FROM stop_mb x
    JOIN ptv.sal2021 sa ON sa.mb_code_2021 = x.mb_code21
  )
  SELECT suburb_name, COUNT(DISTINCT stop_id) AS distinct_stops
  FROM stop_sal
  GROUP BY suburb_name
)
SELECT ROUND(AVG(distinct_stops)::numeric, 2) AS avg_distinct_stops_per_suburb
FROM suburb_counts;


WITH mb_lga AS (
  SELECT m.ogc_fid, l.lga_name_2021
  FROM ptv.mb2021_res_mel m
  JOIN ptv.lga2021 l
    ON l.mb_code_2021 = m.mb_code21
),
lga_stats AS (
  SELECT
    x.lga_name_2021 AS lga_name,
    COUNT(*)                               AS total_res_mb,
    SUM(CASE WHEN r.is_served THEN 0 ELSE 1 END) AS blankspots
  FROM ptv.res_access_mb r
  JOIN mb_lga x ON x.ogc_fid = r.ogc_fid
  GROUP BY x.lga_name_2021
)
SELECT
  lga_name,
  total_res_mb,
  blankspots,
  ROUND(blankspots::numeric / total_res_mb * 100, 2) AS blankspot_pct
FROM lga_stats
ORDER BY blankspot_pct DESC;


WITH bus_stops AS (
    SELECT stop_id, geom
    FROM ptv.stops_routes_mel
    WHERE vehicle_type = 3
),
mb_without_spots AS (
    SELECT m.mb_code21
    FROM ptv.mb2021_mel m
    LEFT JOIN bus_stops b ON m.wkb_geometry && b.geom
    WHERE ST_Contains(m.wkb_geometry, b.geom) IS FALSE
    AND m.mb_cat21 = 'Residential'
),
blank_spot AS (
    SELECT 
        l.lga_name_2021 AS lga_name,
        COUNT(DISTINCT m.mb_code21) AS total_res_mb,
        COUNT(DISTINCT ms.mb_code21) AS blankspots
    FROM ptv.mb2021_mel m
    JOIN ptv.lga2021 l ON m.mb_code21 = l.mb_code_2021
    LEFT JOIN mb_without_spots ms ON m.mb_code21 = ms.mb_code21
    WHERE m.mb_cat21 = 'Residential'
    GROUP BY l.lga_name_2021
)
SELECT 
    lga_name,
    total_res_mb,
    blankspots,
    ROUND(100.0 * blankspots / NULLIF(total_res_mb, 0), 2) AS blankspot_pct
FROM blank_spot
ORDER BY blankspot_pct DESC;



CREATE TABLE ptv.lga_blankspot AS
(
WITH bus_stops AS (
SELECT stop_id, geom
FROM
	ptv.stops_routes_mel
WHERE
	vehicle_type = 3
),
mb_without_spots AS (
SELECT m.mb_code21
FROM ptv.mb2021_mel m
LEFT JOIN bus_stops b ON
	m.wkb_geometry && b.geom
WHERE ST_Contains(m.wkb_geometry, b.geom) IS FALSE
		AND m.mb_cat21 = 'Residential'
),
blank_spot AS (
SELECT
	lga.lga_name_2021 AS lga_name,
	ST_Union(mb.wkb_geometry) AS lga_geom,
	COUNT(DISTINCT mb.mb_code21) AS total_res_mb,
	COUNT(DISTINCT CASE WHEN mws.mb_code21 IS NOT NULL THEN mb.mb_code21 ELSE NULL END) AS blankspots
FROM ptv.mb2021_mel mb
JOIN ptv.lga2021 lga ON
	mb.mb_code21 = lga.mb_code_2021
LEFT JOIN mb_without_spots mws ON
	mb.mb_code21 = mws.mb_code21
WHERE
	mb.mb_cat21 = 'Residential'
GROUP BY
	lga.lga_name_2021
)
SELECT lga_name, lga_geom, total_res_mb, blankspots,
	(blankspots::FLOAT / total_res_mb) * 100 AS blankspot_pct
FROM
	blank_spot
);



