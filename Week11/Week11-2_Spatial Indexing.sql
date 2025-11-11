select * 
from FIT5137.buildings
union
select * 
from FIT5137.paths
union
select * 
from FIT5137.items
union
select employee_id, last_name, job_id, geom 
from hr.employees e 
where geom is not null;


--Exercise

--As the number of objects are growing, to enhance the query performance, create GIST index for all geometry columns in buildings, items, paths and employees.
create index on FIT5137.buildings using gist(geom);
create index on FIT5137.paths using gist(geom);
create index on FIT5137.items using gist(geom);
create index on hr.employees using gist(geom);

--Find all employees that are currently in the Kitchen area
with kitchen as 
(select geom
from FIT5137.buildings b 
where upper(b.object_type) = upper('Kitchen'))
select employee_id,first_name||' '||last_name emp_name
from hr.employees e, kitchen k
where st_within(e.geom,k.geom);
--or
with kitchen as 
(select geom
from FIT5137.buildings b 
where upper(b.object_type) = upper('Kitchen'))
select employee_id,first_name||' '||last_name emp_name
from hr.employees e, kitchen k
where st_contains(k.geom,e.geom)=true;

--The President requires IT assistance. Find the distance from the President to all IT staffs
with it as
(select employee_id, geom
from hr.employees
where upper(job_id) like upper('IT%')),
pres as
(select employee_id, geom
from hr.employees
where upper(job_id) = upper('AD_PRES'))
select pres.employee_id,
it.employee_id,
pres.geom<->it.geom dist
from pres, it
order by dist;

--Modify the query so it shows the first nearest employee’s name
with it as
(select employee_id, first_name||' '||last_name
name, geom
from hr.employees
where upper(job_id) like upper('IT%')),
pres as
(select employee_id, geom
from hr.employees
where upper(job_id) = upper('AD_PRES'))
select pres.employee_id,
it.employee_id,it.name,
pres.geom<->it.geom dist
from pres, it
order by dist
limit 1;

--Modify the query to show the room where this nearest IT employee is located
select it.employee_id,
it.first_name||' '||it.last_name name,
b.object_name
from hr.employees it,
(select employee_id, geom
from hr.employees
where upper(job_id) = upper('AD_PRES') )pres,
FIT5137.buildings b
where upper(job_id) like upper('IT%')
and upper(b.object_type) !=upper('Building')
and st_contains(b.geom,it.geom)=true
order by pres.geom<->it.geom
limit 1;

--The relationship between the pres subquery and the it and b tables is actually a cross join.
--select *
--from hr.employees it,
--(select employee_id, geom
--from hr.employees
--where upper(job_id) = upper('AD_PRES') )pres,
--FIT5137.buildings b
--where upper(job_id) like upper('IT%')
--and upper(b.object_type) !=upper('Building')
--and st_contains(b.geom,it.geom)=true
--order by pres.geom<->it.geom;

--Create a buffer from the President’s location to show the coverage of range search within 1 unit.
select geom
from FIT5137.buildings b
union
select st_buffer(geom,1)
from hr.employees e
where e.job_id ='AD_PRES';

--Find all managers within 1 unit from the President and their current locations
select e.employee_id,
e.first_name||' '||e.last_name name,
e.job_id, b.object_name
from hr.employees e,
hr.employees p,
FIT5137.buildings b
where p.job_id = 'AD_PRES'
and ((e.job_id like '%MAN') or (e.job_id like'%MGR'))
and b.object_type !='Building'
and st_contains(b.geom, e.geom)=true
and e.geom<->p.geom <=1;

--Display the room occupancies in this office
select object_id, object_name,
object_type, count(e.employee_id)
from FIT5137.buildings b left outer join hr.employees e
on st_contains(b.geom,e.geom)=true
where object_type!='Building'
group by object_id, object_name;

--In this task, you are required to identify the 0.5 unit Bins catchment in the office.
-- show the bins catchment within 0.5 unit from eachrooms
select st_buffer(geom,0.5)
from FIT5137.items i
where i.object_name like '%Bin'
union
select geom from FIT5137.buildings b ;


-- show the distance between bins and rooms, where the distance is less than 0.5 unit
select b.object_name , i.object_id ,i.object_name ,b.geom<->i.geom dist
from FIT5137.items i,FIT5137.buildings b
where i.object_name like '%Bin' and b.object_type !='Building'
and st_intersects(st_buffer(i.geom,0.5),b.geom)=true
order by b.object_name;


-- show the number of accessible bins from each rooms
select
	b.object_name,
	sum(case
		when
			st_intersects(st_buffer(i.geom, 0.5), b.geom)= true
			then 1
		else 0
end) accessible
from
	FIT5137.buildings b,
	FIT5137.items i
where
	i.object_name like '%Bin'
	and b.object_type != 'Building'
group by
	b.object_name
order by
	2 desc;