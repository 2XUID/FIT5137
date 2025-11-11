CREATE SCHEMA IF NOT EXISTS a4_quiz AUTHORIZATION postgres;
SET search_path TO a4_quiz, public;

DROP TABLE IF EXISTS a4_quiz.crash_in_metropolitan;
DROP TABLE IF EXISTS a4_quiz.victorian_road_crash;
DROP TABLE IF EXISTS a4_quiz.melbourne_metro;
DROP TABLE IF EXISTS a4_quiz.person;
DROP TABLE IF EXISTS a4_quiz.atmospheric_condition;
DROP TABLE IF EXISTS a4_quiz.road_surface_cond;

SELECT GeometryType(wkb_geometry) AS gtype, ST_SRID(wkb_geometry) AS srid
FROM a4_quiz.melbourne_metro
LIMIT 5;

-- 1) Person.csv
DROP TABLE IF EXISTS a4_quiz.person;
CREATE TABLE a4_quiz.person(
  accident_no         varchar,
  person_id           varchar,
  vehicle_id          varchar,
  sex                 varchar,
  age_group           varchar,
  inj_level           varchar,
  inj_level_desc      varchar,
  road_user_type      varchar,
  road_user_type_desc varchar
);
COPY a4_quiz.person
FROM '/data/qdata/3.Person.csv'
WITH (FORMAT csv, HEADER true, DELIMITER ',');

-- 2) Atmospheric_condition.csv
DROP TABLE IF EXISTS a4_quiz.atmospheric_condition;
CREATE TABLE a4_quiz.atmospheric_condition(
  accident_no        varchar,
  atmosph_cond_seq   varchar,
  atmosph_cond       varchar,
  atmosph_cond_desc  varchar
);
COPY a4_quiz.atmospheric_condition
FROM '/data/qdata/1.Atmospheric_cond.csv'
WITH (FORMAT csv, HEADER true, DELIMITER ',');

-- 3) road_surface_cond.csv
DROP TABLE IF EXISTS a4_quiz.road_surface_cond;
CREATE TABLE a4_quiz.road_surface_cond(
  accident_no       varchar,
  surface_cond_seq  varchar,
  surface_cond      varchar,
  surface_cond_desc varchar
);
COPY a4_quiz.road_surface_cond
FROM '/data/qdata/4.road_surface_cond.csv'
WITH (FORMAT csv, HEADER true, DELIMITER ',');


ALTER TABLE a4_quiz.melbourne_metro
  ALTER COLUMN wkb_geometry TYPE geometry(MultiPolygon,7844)
  USING ST_SetSRID(wkb_geometry,7844);

ALTER TABLE a4_quiz.victorian_road_crash
  ALTER COLUMN wkb_geometry TYPE geometry(Point,7844)
  USING ST_SetSRID(wkb_geometry,7844);

ALTER TABLE IF EXISTS a4_quiz.victorian_road_crash DROP COLUMN IF EXISTS ogc_fid;

CREATE INDEX IF NOT EXISTS idx_metro_geom
  ON a4_quiz.melbourne_metro USING GIST (wkb_geometry);
CREATE INDEX IF NOT EXISTS idx_crash_geom
  ON a4_quiz.victorian_road_crash USING GIST (wkb_geometry);
CREATE INDEX IF NOT EXISTS idx_person_accident_no ON a4_quiz.person(accident_no);
CREATE INDEX IF NOT EXISTS idx_atmo_accident_no   ON a4_quiz.atmospheric_condition(accident_no);
CREATE INDEX IF NOT EXISTS idx_road_accident_no   ON a4_quiz.road_surface_cond(accident_no);


DROP TABLE IF EXISTS a4_quiz.crash_in_metropolitan;
CREATE TABLE a4_quiz.crash_in_metropolitan AS
SELECT v.*
FROM   a4_quiz.victorian_road_crash v
JOIN   a4_quiz.melbourne_metro m
  ON   ST_Contains(m.wkb_geometry, v.wkb_geometry);

CREATE INDEX IF NOT EXISTS idx_cim_geom
  ON a4_quiz.crash_in_metropolitan USING GIST (wkb_geometry);


SELECT COUNT(*) AS crash_rows_in_metro
FROM a4_quiz.crash_in_metropolitan;

SELECT severity, road_name, road_geometry,
       COUNT(CASE WHEN police_attend='Yes' THEN 1 END) AS "Police attend",
       COUNT(CASE WHEN police_attend='No'  THEN 1 END) AS "Police not attend"
FROM   a4_quiz.crash_in_metropolitan cim
JOIN   a4_quiz.melbourne_metro mm
  ON   ST_Contains(mm.wkb_geometry, cim.wkb_geometry)
WHERE  mm.ogc_fid = '1'
GROUP BY road_geometry, severity, road_name
HAVING COUNT(CASE WHEN police_attend='No' THEN 1 END) >
       COUNT(CASE WHEN police_attend='Yes' THEN 1 END)
ORDER BY "Police not attend" DESC;


SELECT ST_MakeLine(cim.wkb_geometry)
FROM a4_quiz.crash_in_metropolitan cim
JOIN a4_quiz.melbourne_metro mm 
ON st_contains(st_transform(st_setsrid(mm.wkb_geometry, 4326), 7844), st_transform(cim.wkb_geometry, 7844))
WHERE road_name = 'FLINDERS'
AND road_type = 'STREET'
AND mm.ogc_fid = '371';



select st_makeline(wkb_geometry)
from (select cim.wkb_geometry
from a4_quiz.crash_in_metropolitan cim 
join a4_quiz.melbourne_metro mm 
 on st_contains(st_transform(st_setsrid(mm.wkb_geometry,4326),7844),st_transform(cim.wkb_geometry,7844)) 
where road_name = 'FLINDERS' 
 and road_type = 'STREET' 
 and mm.ogc_fid = '371' 
order by st_y(cim.wkb_geometry), st_x(cim.wkb_geometry)) sub;



with order_acc_point as (
select cim.accident_no, cim.wkb_geometry as geometry
from a4_quiz.crash_in_metropolitan cim
join a4_quiz.melbourne_metro mm 
on st_contains(st_transform(st_setsrid(mm.wkb_geometry, 4326), 7844), st_transform(cim.wkb_geometry, 7844))
where road_name = 'FLINDERS' 
and road_type = 'STREET' 
and mm.ogc_fid = '371'
order by st_y(cim.wkb_geometry), st_x(cim.wkb_geometry))
select st_makeline(geometry)
from order_acc_point;




SELECT st_makeline(wkb_geometry)
FROM (
    SELECT cim.wkb_geometry
    FROM a4_quiz.crash_in_metropolitan cim
    JOIN a4_quiz.melbourne_metro mm
        ON st_contains(
            st_transform(st_setsrid(mm.wkb_geometry, 4326), 7844), 
            st_transform(cim.wkb_geometry, 7844)
        )
    WHERE road_name = 'FLINDERS'
        AND road_type = 'STREET'
        AND mm.ogc_fid = '371'
) subquery;



-----------------


select
	*
from
	a4_quiz.victorian_road_crash
where
	st_within(st_setsrid(wkb_geometry, 7844), (select st_union(st_setsrid(wkb_geometry, 7844)) from a4_quiz.melbourne_metro mm));

select
	*
from
	a4_quiz.victorian_road_crash
where
	st_contains(st_setsrid(wkb_geometry, 7844), (select st_union(st_setsrid(wkb_geometry, 7844)) from a4_quiz.melbourne_metro));

select
	*
from
	a4_quiz.victorian_road_crash
where
	st_touches( (select st_union(st_setsrid(wkb_geometry, 7844))from a4_quiz.melbourne_metro mm), st_setsrid(wkb_geometry, 7844) );

select
	*
from
	a4_quiz.victorian_road_crash
where
	st_contains( (select st_union(st_setsrid(wkb_geometry, 7844)) from a4_quiz.melbourne_metro), st_setsrid(wkb_geometry, 7844));

select
	*
from
	a4_quiz.victorian_road_crash
where
	st_intersects(st_setsrid(wkb_geometry, 7844), (select st_union(st_setsrid(wkb_geometry, 4326)) from a4_quiz.melbourne_metro));


WITH zone AS (
  SELECT
    ST_UnaryUnion(                 -- dissolve to one multipart geometry
      ST_Collect(
        ST_Transform(ST_SetSRID(mm.wkb_geometry, 4326), 8055)  -- to metres (MGA2020 / Zone 55)
      )
    ) AS geom_8055
  FROM a4_quiz.melbourne_metro mm
  WHERE mm.ogc_fid IN (61, 109, 368, 493, 496, 571)
),
area AS (
  SELECT ROUND( ST_Area(geom_8055) / 1000000.0 , 2) AS total_area_km2
  FROM zone
),
acc AS (
  SELECT COUNT(*)::int AS total_accidents
  FROM a4_quiz.victorian_road_crash v
  CROSS JOIN zone z
  WHERE ST_Intersects(                      -- includes boundary points
    ST_Transform(ST_SetSRID(v.wkb_geometry, 4326), 8055),
    z.geom_8055
  )
)
SELECT a.total_area_km2, acc.total_accidents
FROM area a, acc;

WITH zone AS (
  SELECT ST_UnaryUnion(ST_Collect(ST_SetSRID(mm.wkb_geometry, 4326))) AS geom_4326
  FROM a4_quiz.melbourne_metro mm
  WHERE mm.ogc_fid IN (61, 109, 368, 493, 496, 571)
)
SELECT
  ROUND( ST_Area(geom_4326::geography) / 1000000.0 , 2) AS total_area_km2,
  (
    SELECT COUNT(*)::int
    FROM victorian_road_crash v
    WHERE ST_Intersects(
      ST_SetSRID(v.wkb_geometry, 4326)::geography,
      (SELECT geom_4326::geography FROM zone)
    )
  ) AS total_accidents
FROM zone;












--------------
with total_accidents as (
select
	COUNT(*) as total_count
from
	atmospheric_cond

),

accidents_by_conditions as (
select
	ac.ATMOSPH_COND_Desc as atmospheric_condition,
	rsc.surface_cond_desc as road_surface_condition,
	COUNT(*) as count
from
	crash_in_metropolitan cim
join 

        atmospheric_cond ac on
	cim.accident_no = ac.accident_no
join 

        road_surface_cond rsc on
	cim.accident_no = rsc.accident_no
group by
	ac.ATMOSPH_COND_Desc,
	rsc.surface_cond_desc

)

select
	atmospheric_condition,
	road_surface_condition,
	count,
	ROUND((count::FLOAT / (select total_count from total_accidents)::FLOAT)::numeric * 100, 2) as percentage
from
	accidents_by_conditions
order by
	percentage desc
limit 1;




WITH zone AS (
  SELECT
    ST_UnaryUnion(
      ST_Collect(
        ST_Transform(ST_SetSRID(mm.wkb_geometry, 4326), 8055)
      )
    ) AS geom_8055
  FROM a4_quiz.melbourne_metro mm
  WHERE mm.ogc_fid IN (61, 109, 368, 493, 496, 571)
),
area AS (
  SELECT ROUND( (ST_Area(geom_8055)::numeric / 1000000), 2 ) AS total_area_km2
  FROM zone
),
acc AS (
  SELECT COUNT(*)::int AS total_accidents
  FROM a4_quiz.victorian_road_crash v
  CROSS JOIN zone z
  WHERE ST_Intersects(
    ST_Transform(ST_SetSRID(v.wkb_geometry, 4326), 8055),
    z.geom_8055
  )
)
SELECT a.total_area_km2, acc.total_accidents
FROM area a, acc;


WITH pts AS (
  SELECT
    accident_no,
    ST_Transform(wkb_geometry, 4326)::geography AS geog
  FROM a4_quiz.crash_in_metropolitan
  WHERE accident_no IN ('T20120020882','T20130025814')
    AND road_name ILIKE 'CALDER'     
    AND road_type = 'FREEWAY'
),
a AS (SELECT geog FROM pts WHERE accident_no = 'T20120020882'),
b AS (SELECT geog FROM pts WHERE accident_no = 'T20130025814')
SELECT
  ROUND( (ST_Distance((SELECT geog FROM a), (SELECT geog FROM b)) / 1000.0)::numeric, 2 ) AS distance_km;


WITH zone AS (
  SELECT

    ST_UnaryUnion(
      ST_Collect(
        ST_Transform( ST_SetSRID(mm.wkb_geometry, 7844), 8055 )
      )
    ) AS geom_8055
  FROM a4_quiz.melbourne_metro mm
  WHERE mm.ogc_fid IN (61, 109, 368, 493, 496, 571)
),
area AS (
  SELECT
    ROUND( (ST_Area(geom_8055) / 1000000.0)::numeric, 2 ) AS total_area_km2
),
acc AS (
  SELECT COUNT(*)::int AS total_accidents
  FROM a4_quiz.crash_in_metropolitan cim
  CROSS JOIN zone z
  WHERE ST_Intersects( ST_Transform(cim.wkb_geometry, 8055), z.geom_8055 )
)
SELECT a.total_area_km2, acc.total_accidents
FROM area a, acc;

