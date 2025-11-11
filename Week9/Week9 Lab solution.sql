select * 
from FIT5137.buildings
union
select * 
from FIT5137.paths
union
select * 
from FIT5137.items;



insert into FIT5137.buildings
values (1120,'R-09 Meeting Room','Meeting',
st_makepolygon( st_geomfromtext('linestring(0.1 0.3, 1 0.3, 1 0.1, 0.1 0.1, 0.1 0.3)')));

insert into FIT5137.paths
values('3120','New Entrance 01','Entrance',st_geomfromtext('linestring(1.25 0.95, 1.25 1)'));

insert into FIT5137.paths
values('3121','New Entrance 02','Entrance',st_geomfromtext('linestring(1.25 0.95, 1.25 0.9)'));

insert into FIT5137.items
values('5008','Recycle Box','Misc', st_point(1.7,1.15));

insert into FIT5137.items
values('5009','Rubbish Box','Misc', st_point(1.75,1.15));

update FIT5137.paths
set geom = st_geomfromtext('linestring(1.6 0.4, 1.651 0.349)')
where object_id ='3112';


--exercise

--duplication
select * from fit5137.buildings b ;


-- Buildings 
select b.object_id, b.object_name 
from FIT5137.buildings b, FIT5137.buildings b2 
where st_equals(b.geom, b2.geom) and b.object_id != b2.object_id; 
-- Paths 
select p.object_id, p.object_name 
from FIT5137.paths p, FIT5137.paths p2 
where st_equals(p.geom, p2.geom) and p.object_id != p2.object_id; 
-- Items 
Select i.object_id, i.object_name 
from FIT5137.items i, FIT5137.items i2 
where st_equals(i.geom, i2.geom) and i.object_id != i2.object_id;

--remove duplication
select
	i.geom,
	max(object_id) del
from
	FIT5137.buildings i
group by
	i.geom
having
	count(*)>1;


--    WITH dup_geom AS (SELECT i.geom, MAX(object_id) del FROM FIT5137.buildings i GROUP BY i.geom HAVING COUNT(*)>1): This is defining a CTE named dup_geom. 
--    This CTE is selecting the geom column and the maximum object_id for each group of rows that have the same geom. 
--    The HAVING COUNT(*)>1 clause means that only groups with more than one row (i.e., duplicates) are included.
--
--    DELETE FROM FIT5137.buildings i2 USING dup_geom WHERE i2.object_id = dup_geom.del: This is the main query, and it's deleting rows from the FIT5137.buildings table. 
--It's using the dup_geom CTE to identify which rows to delete. Specifically, it's deleting rows where the object_id is equal to the del column in the dup_geom CTE. 
--Since del is the maximum object_id for each group of duplicate rows, this will leave one row (the one with the smallest object_id) for each group of duplicates.

with dup_geom as (
select
	i.geom,
	max(object_id) del
from
	FIT5137.buildings i
group by
	i.geom
having
	count(*)>1)
delete
from
	FIT5137.buildings i2
		using dup_geom
where
	i2.object_id = dup_geom.del;



with dup_geom as (
select
	i.geom,
	max(object_id) del
from
	FIT5137.paths i
group by
	i.geom
having
	count(*)>1)
delete
from
	FIT5137.paths i2
		using dup_geom
where
	i2.object_id = dup_geom.del;


with dup_geom as (
select
	i.geom,
	max(object_id) del
from
	FIT5137.items i
group by
	i.geom
having
	count(*)>1)
delete
from
	FIT5137.items i2
		using dup_geom
where
	i2.object_id = dup_geom.del;
	
--Which rooms have the most entrances?

--WITH dist AS (SELECT b.object_name object_name, COUNT(p.object_name) cnt FROM FIT5137.buildings b JOIN FIT5137.paths p ON ST_Touches(b.geom, p.geom) GROUP BY b.object_name): This is defining a common table expression (CTE) named dist. 
--The CTE is joining the buildings table and the paths table based on whether their geometries touch (i.e., whether the path is an entrance to the building). 
--It's then grouping the results by building name, and for each building, it's counting the number of entrances. The result is a table with a row for each building, and columns for the building name and the count of entrances.
--
--SELECT object_name, cnt FROM dist WHERE cnt = (SELECT MAX(cnt) FROM dist): This is the main query, and it's selecting the building names and counts from the dist CTE, but only for rows where the count is equal to the maximum count in the dist CTE. 
--This effectively finds the buildings with the most entrances.

--method 1
with dist as 
(select b.object_name object_name, count(p.object_name) cnt 
from FIT5137.buildings b join FIT5137.paths p 
on st_touches(b.geom, p.geom) 
group by b.object_name)
select object_name, cnt 
from dist 
where cnt = (select max(cnt) from dist);
--method 2
with dist as 
(
select b.object_name object_name, count(*) cnt 
from FIT5137.buildings b join FIT5137.paths p 
on st_intersects(b.geom, p.geom) 
where b.object_type != 'Building' and p.object_type = 'Entrance'
group by b.object_name)
select object_name, cnt 
from dist 
where cnt = (select max(cnt) from dist);

--Which is a more accurate solution, although the results are the same?


--Find the number of rooms that are accessible from each corridor. 
--A room is connected to a corridor if there is an entrance to the corridor. 
--Make sure you exclude the building in this query.
--Answer:
with corrs as (
select
	*
from
	FIT5137.paths p
where
	p.object_type = 'Corridor'),
ents as (
select
	*
from
	FIT5137.paths p2
where
	p2.object_type = 'Entrance'),
group_ents as (
select
	c.object_name,
	st_union(e.geom) geom
from
	corrs c,
	ents e
where
	st_touches(c.geom,
	e.geom)
group by
	c.object_name)
select
	g.object_name,count(b.geom)
from
	FIT5137.buildings b,
	group_ents g
where
	b.object_type != 'Building'
	and st_intersects(b.geom,
	g.geom)
group by
	g.object_name;

--Find the room that has entrance to two corridors
with entrance as
(select b.object_name , st_union(p.geom, b.geom) geom
from FIT5137.paths p,
FIT5137.buildings b
where p.object_type = 'Entrance'
and st_intersects(b.geom, p.geom)
and b.object_type !='Building'
group by b.object_name, p.geom, b.geom)
select sub.object_name
from (select e.object_name,count(distinct p1.object_name) as count
from entrance e,FIT5137.paths p1
where p1.object_type ='Corridor'
and st_intersects(e.geom,p1.geom)
group by e.object_name) sub
where sub.count >= 2;


select b.object_name , st_union(p.geom, b.geom) geom
from FIT5137.paths p,
FIT5137.buildings b
where p.object_type = 'Entrance'
and st_intersects(b.geom, p.geom)
and b.object_type !='Building'
group by b.object_name, p.geom, b.geom;

--Find the longest corridors
with corr_len as
(select p.object_name,
st_length(p.geom) len
from FIT5137.paths p)
select object_name, len
from corr_len
where len = (select max(len)
from corr_len);



--New carpet will be installed to the whole corridor areas. 
--Find the total area for the new carpet. Exclude all rooms in this calculation. Use planar as the unit. You may round the result to 2 decimal points.
select * from FIT5137.buildings b;

with room as (select st_union(b2.geom) geom 
from FIT5137.buildings b2 where b2.object_type != 'Building') 
select round(st_area(st_difference(b.geom, room.geom))::numeric, 2) as carpet_size 
from FIT5137.buildings b, room 
where b.object_type = 'Building';


--The new wallpaper will be installed on all meeting rooms. 
--Find the total length of all meeting rooms. Use planar distance for this purpose.
select
sum(st_length(st_boundary(b.geom))) meeting_room
from FIT5137.buildings b
where b.object_type = 'Meeting';

select
st_length(st_boundary(b.geom))
from FIT5137.buildings b
where b.object_type = 'Meeting';


/*
****************************
Part B
****************************
*/

create table FIT5137.ltu_buildings as
select * from FIT5137.buildings 
where 1>2;

create table FIT5137.ltu_paths as
select * from FIT5137.paths 
where 1>2;

create table FIT5137.ltu_cafes as
select * from FIT5137.items 
where 1>2;

select st_point(145.04842538133056,-37.72071934719953);

--building
insert into FIT5137.ltu_buildings 
values (1001, 'Student Union','Building',		
st_makepolygon(st_geomfromtext('LINESTRING(
		145.0480758216422 -37.72052528577825, 
		145.0480726053599 -37.72097082866325, 
		145.0478238841943 -37.72097167730086, 
		145.04782817470811 -37.72052358842805, 
		145.0480758216422 -37.72052528577825
		)'))
		);
	
insert into FIT5137.ltu_buildings 
values (1002, 'Agora East','Building',
st_makepolygon(st_geomfromtext('LINESTRING(
		145.0489470110929 -37.720527831706356, 
		145.048951301443 -37.720963190794855, 
		145.04875370727473 -37.720963727188916, 
		145.04875370727473 -37.72052899095957, 
		145.0489470110929 -37.720527831706356
		)'))
	);

select * 
from FIT5137.ltu_buildings
where object_type='Building';

--path
insert into FIT5137.ltu_paths 
values (2001,null,'Footpath',
	st_geomfromtext('linestring(
	145.0472854343536 -37.72052358842805, 
	145.04780457465796 -37.72052019385703, 
	145.04809953373802 -37.72051795488079, 
	145.04873988522672 -37.72051340458501, 
	145.0489619072088 -37.72051455848027, 
	145.04954540382903 -37.72050776574361 
	)')
	);

insert into FIT5137.ltu_paths 
values (2002,null,'Footpath',
	st_geomfromtext('linestring(
	145.04780457465796 -37.72052019385703, 
	145.0478088650081 -37.72098865024522, 
	145.04804268430001 -37.720981861080894, 
	145.0481006132364 -37.7209852556955, 
	145.0487355947129 -37.72097846646612, 
	145.04897370435495 -37.72097761782859, 
	145.0489619072088 -37.72051455848027 
	)')
	);

insert into FIT5137.ltu_paths 
values (2003,null,'Footpath',
	st_geomfromtext('linestring(
	145.0481006132364 -37.7209852556955, 
	145.04809953373802 -37.72051795488079, 
	145.0481006132364 -37.7203029376211, 
	145.0481091941003 -37.719932921744935 
	)')
	);

insert into FIT5137.ltu_paths 
values (2004,null,'Footpath',
	st_geomfromtext('linestring(
	145.0487355947129 -37.72097846646612, 
	145.04873988522672 -37.72051340458501,
	145.04873567862444 -37.72035153172092, 
	145.04873567862444 -37.71992698111725 
	)')
);

select * 
from FIT5137.ltu_paths;


--cafe
insert into FIT5137.ltu_cafes 
values(3001,'Graffali''s Cafe','Cafe',
	st_point(145.04804054751614, -37.72075330215177));

insert into FIT5137.ltu_cafes 
values(3002,'Caffeine','Cafe',
	st_point(145.04849737878285, -37.72100901792871)); 

insert into FIT5137.ltu_cafes 
values(3003,'Bachelor of Coffee','Cafe',
	st_point(145.04860154020318, -37.7210022287015));

select * 
from FIT5137.ltu_cafes lc ;

select * from FIT5137.ltu_buildings lb 
union
select * from FIT5137.ltu_paths lb
union
select * from FIT5137.ltu_cafes lb;