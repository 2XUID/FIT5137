--ls /data/vector/world-administrative-boundaries

DROP SCHEMA cse3dms;

CREATE SCHEMA cse3dms;

--ogr2ogr PG:"dbname=gisdb user=postgres" "/data/vector/world-administrative-boundaries/world-administrative-boundaries.shp" -nln cse3dms.countries -overwrite -nlt MULTIPOLYGON




/* Temrminal 
 * --check container's information
 * docker container ls
 * --Asscss your container. Please change <container_name or container_ID> to your container ID
 * docker exec -it <container_name or container_ID> bash
 * --create countries table
 * ogr2ogr PG:"dbname=gisdb user=postgres" "/data/vector/world-administrative-boundaries/world-administrative-boundaries.shp" -nln cse3dms.countries -overwrite -nlt MULTIPOLYGON
 * 
 *     PG:"dbname=gisdb user=postgres": This part of the command establishes a connection to a PostgreSQL database named "gisdb" 
 * using the user "postgres." 
 * The data from the shapefile will be imported into this database.

    "/data/vector/world-administrative-boundaries/world-administrative-boundaries.shp": This is the source file path, 
    pointing to a shapefile named "world-administrative-boundaries.shp." 
    Shapefiles are a common geospatial data format.

    -nln cse3dms.countries: Here, the -nln flag specifies the target table name for the data to be loaded into the PostgreSQL database. 
    In this case, it's "cse3dms.countries," which indicates the schema and table name where the data will be stored.

    -overwrite: This flag instructs ogr2ogr to overwrite the existing table in the PostgreSQL database if it already exists. If the table doesn't exist, it will be created.

    -nlt MULTIPOLYGON: The -nlt flag specifies the desired geometry type for the new table. In this case, it's set to "MULTIPOLYGON," 
    which is a geometry type used to represent complex, multi-polygon shapes.
 */
--docker exec -it 25d psql -U postgres gisdb


SELECT *
FROM cse3dms.countries;

alter table cse3dms.countries 
rename column iso_3166_1_ to country_code;

--Create the extension to access external data source
create extension file_fdw;

--Create Foreign Data Wrapper Server
create server my_csv foreign data wrapper file_fdw;


drop table cse3dms.ext_airport;

CREATE TABLE cse3dms.ext_airport(
  airport_id numeric,
  airport_type varchar,
  airport_name varchar,
  latitude FLOAT,
  longitude FLOAT,
  elevation FLOAT,
  continent varchar,
  country_code varchar,
  region varchar,
  city text,
  iata_code varchar
);
--Note:
--PostgreSQL will accept data within the specified data types without requiring additional range constraints.e.g.object_id int in the lab 10.
--text : variable-length character string.
--Data type: https://www.postgresql.org/docs/current/datatype.html



-- Load data using COPY method
COPY cse3dms.ext_airport(airport_id, airport_type, airport_name, latitude, longitude, elevation, continent, country_code, region, city, iata_code)
FROM '/data/vector/airport/airports.csv' 
delimiter ','
csv header;

create table cse3dms.airports as
select 	ea.airport_id ,
		ea.iata_code, 
		ea.airport_type ,
		ea.airport_name ,
		st_setsrid(st_point(ea.longitude,ea.latitude),4326) geom,
		ea.elevation ,
		ea.continent ,
		ea.country_code ,
		ea.region ,
		ea.city 
from cse3dms.ext_airport ea ;

select *
from cse3dms.airports a ;




--Create the foreign table for the flight route
create foreign table cse3dms.ext_flights 
(origin text,
 dest   text) server my_csv
 options (filename '/data/vector/airport/flight_route.csv', format 'csv', header 'true');

--Verify the data using the following script:
select count(*) from cse3dms.ext_flights;

select ef.origin, ao.geom or_geom, ef.dest, ad.geom dest_geom
from cse3dms.ext_flights ef
join cse3dms.airports ao 
on (ao.iata_code = ef.origin)
join cse3dms.airports ad 
on (ad.iata_code = ef.dest);

create table cse3dms.flights as
select ef.origin, ef.dest, st_makeline(ao.geom , ad.geom ) geom
from cse3dms.ext_flights ef
join cse3dms.airports ao 
on (ao.iata_code = ef.origin)
join cse3dms.airports ad 
on (ad.iata_code = ef.dest);

--Verify the data by using the following script:
select * from cse3dms.flights;


--part B
--Find all airports that are not connected to any other airports. Show the iata_code, airport_name, and country_code
select iata_code, airport_name, country_code
from cse3dms.airports
where iata_code not in (select origin
from cse3dms.flights)
and iata_code not in (select dest
from cse3dms.flights);


--Using the same column, show all airports in Australia. 
--Hint: The country name can be found from cse3dms.countries,Cse3dms.airports and cse3dms.countries have identical country_code
select iata_code , airport_name, geom
from cse3dms.airports a
where country_code = (select country_code
from cse3dms.countries c
where c."name" = 'Australia');

--Find the longest flight from Australia
with au_airports as
(select iata_code
from cse3dms.airports a
where country_code = (select country_code from cse3dms.countries c where c."name" = 'Australia'))
select max(st_length(geom::geography)/1000) dist_km
from cse3dms.flights
where origin in (select iata_code from au_airports);

--divides the result by 1000 to convert the length from meters to kilometers.


--Identify the origin and the destination airport for the longest direct flight from Australia
with au_airports as
(select iata_code
from cse3dms.airports a
where country_code = (select country_code from cse3dms.countries c where c."name" = 'Australia'))
select ao.iata_code , ao.airport_name ||'-'|| ao.country_code origin,
ad.iata_code , ad.airport_name ||'-'|| ad.country_code destination,
st_length(f.geom::geography)/1000 dist_km
from cse3dms.flights f
join cse3dms.airports ao
on (f.origin=ao.iata_code)
join cse3dms.airports ad
on (f.dest = ad.iata_code)
where origin in (select iata_code from au_airports)
order by dist_km desc
limit 1;

--Identify all Australian airports that are not located in the Australia mainland.
select a.iata_code , a.airport_name, a.geom
from cse3dms.airports a,
(select c.wkb_geometry geom from cse3dms.countries c
where c."name"='Australia') au
where a.country_code ='AU'
and st_contains(au.geom, a.geom)=false;


--Provide a density analysis for each country, 
--which show the coverage area in sqkm for each airport in the country. Create a table named “cse3dms.country_airports” to keep the SQL result.

create table cse3dms.country_airports as
with country_airports as
(select a.country_code, count(*) num
from cse3dms.airports a
group by a.country_code)
select c.name, c.country_code , st_area(wkb_geometry::geography)/1000000 sqkm,
ca.num, round(st_area(wkb_geometry::geography)::numeric/1000000/ca.num,2) airport_coverage,
c.wkb_geometry geom
from cse3dms.countries c
join country_airports ca
on (c.country_code = ca.country_code)
order by 1;

select * from cse3dms.country_airports;

--Create a query to analyse the number of connections for each country. 
--a
select origin.iata_code or_iata, origin.country_code or_cc,
dest.iata_code d_iata, dest.country_code d_cc,
origin.iata_code||'('||origin.country_code||') -> '||dest.iata_code||'('||dest.country_code||')' routes
from cse3dms.airports origin
join cse3dms.flights f
on (origin.iata_code = f.origin)
join cse3dms.airports dest
on (dest.iata_code=f.dest);

--b
with flights as (
select origin.iata_code or_iata, origin.country_code or_cc,
dest.iata_code d_iata, dest.country_code d_cc,
origin.iata_code||'('||origin.country_code||') -> '||dest.iata_code||'('||dest.country_code||')' routes
from cse3dms.airports origin
join cse3dms.flights f
on (origin.iata_code = f.origin)
join cse3dms.airports dest
on (dest.iata_code=f.dest))
select c.name, routes
from cse3dms.countries c
join flights f
on (c.country_code = f.or_cc);

--c
with flights as
(
select origin.iata_code or_iata, origin.country_code or_cc,
dest.iata_code d_iata, dest.country_code d_cc,
origin.iata_code||'('||origin.country_code||') -> '||dest.iata_code||'('||dest.country_code||')' routes
from cse3dms.airports origin
join cse3dms.flights f
on (origin.iata_code = f.origin)
join cse3dms.airports dest
on (dest.iata_code=f.dest))
select c.name, count(routes) routes
from cse3dms.countries c
join flights f
on (c.country_code = f.or_cc)
group by c.name
order by routes desc;

--d
create table cse3dms.country_connections as
with flights as
(select origin.iata_code or_iata,
origin.country_code or_cc,
dest.iata_code d_iata,
dest.country_code d_cc,
origin.iata_code || '(' || origin.country_code || ') -> ' || dest.iata_code || '(' || dest.country_code || ')' routes
from
cse3dms.airports origin
join cse3dms.flights f on
(origin.iata_code = f.origin) join cse3dms.airports dest on
(dest.iata_code = f.dest))
select c.name, count(routes) routes, c.wkb_geometry geom
from cse3dms.countries c
join flights f on (c.country_code = f.or_cc)
group by c.name,c.wkb_geometry
order by routes desc;



select * from cse3dms.country_connections;


/*Launch QGIS to create a heatmap for country_connections
 * 
 */


--new added question
--a
with flights as (
select origin.iata_code or_iata, origin.country_code or_cc,
dest.iata_code d_iata, dest.country_code d_cc,
origin.iata_code||'('||origin.country_code||') -> '||dest.iata_code||'('||dest.country_code||')' routes,
case 
when origin.country_code != dest.country_code then 'Y'
else NULL
end intl_status
from cse3dms.airports origin 
join cse3dms.flights f 
on (origin.iata_code = f.origin)
join cse3dms.airports dest 
on (dest.iata_code=f.dest))
select c.name, routes, intl_status
from cse3dms.countries c 
join flights f
on (c.country_code = f.or_cc);


--b
with flights as (
select origin.iata_code or_iata, origin.country_code or_cc,
dest.iata_code d_iata, dest.country_code d_cc,
origin.iata_code||'('||origin.country_code||') -> '||dest.iata_code||'('||dest.country_code||')' routes,
case 
when origin.country_code != dest.country_code then 'Y'
else NULL
end intl_status
from cse3dms.airports origin 
join cse3dms.flights f 
on (origin.iata_code = f.origin)
join cse3dms.airports dest 
on (dest.iata_code=f.dest))
select c.name, count(intl_status) intl_departures
from cse3dms.countries c 
join flights f
on (c.country_code = f.or_cc)
group by c.name
order by 2 desc;

--c
create table cse3dms.country_intl_dept as
with flights as (
select origin.iata_code or_iata, origin.country_code or_cc,
dest.iata_code d_iata, dest.country_code d_cc,
origin.iata_code||'('||origin.country_code||') -> '||dest.iata_code||'('||dest.country_code||')' routes,
case 
when origin.country_code != dest.country_code then 'Y'
else NULL
end intl_status
from cse3dms.airports origin 
join cse3dms.flights f 
on (origin.iata_code = f.origin)
join cse3dms.airports dest 
on (dest.iata_code=f.dest))
select c.name, count(intl_status) intl_departures, c.wkb_geometry geom
from cse3dms.countries c 
join flights f
on (c.country_code = f.or_cc)
group by c.name, c.wkb_geometry
order by 2 desc;




