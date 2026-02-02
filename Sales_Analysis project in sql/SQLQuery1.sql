select 
year(order_date) as order_year,
month(order_date) as order_month,
sum(sales_amount) as total_sales,
count(customer_key) as total_customer,
sum(quantity) as total_quantity
from [gold.fact_sales]
where order_date is not null
group by year(order_date), month(order_date)
order by year(order_date), month(order_date) ;

select 
DATETRUNC(month, order_date) as order_month,
sum(sales_amount) as total_sales,
count(customer_key) as total_customer,
sum(quantity) as total_quantity
from [gold.fact_sales]
where order_date is not null
group by DATETRUNC(month, order_date) 
order by DATETRUNC(month, order_date)  ;

select 
FORMAT(order_date ,'yyyy-MMM') as order_month,
sum(sales_amount) as total_sales,
count(customer_key) as total_customer,
sum(quantity) as total_quantity
from [gold.fact_sales]
where order_date is not null
group by FORMAT(order_date ,'yyyy-MMM')
order by FORMAT(order_date ,'yyyy-MMM')  ;


-- calculate the total sales per month 
-- and the running total sales over time
select
order_date,
total_sales,
avg_price,
--window function
sum(total_sales) over(order by order_date) as running_total_sales,
avg(avg_price) over(order by order_date) as moving_avg_price
from
(
select 
DATETRUNC(year, order_date) as order_date,
sum(sales_amount) as total_sales,
avg(price) as avg_price
from [gold.fact_sales]
where order_date is not null
group by DATETRUNC(year, order_date) 
)t

-- analyze the yearly performance of product by comparing their sales
-- to both the avg sales performance of the product and the previous year's sales

with yearly_product_sales as (
select 
year(f.order_date) as order_year,
p.product_name,
sum(sales_amount) as currunt_sales
from [gold.fact_sales]  f
left join [gold.dim_products] p
on f.product_key = p.product_id
where f.order_date is not null
group by year(f.order_date) ,
p.product_name
)
select 
order_year,
product_name,
currunt_sales,
avg(currunt_sales) over(partition by product_name) as avg_sales,
currunt_sales-avg(currunt_sales) over(partition by product_name)  as diff_avg,
case when currunt_sales-avg(currunt_sales) over(partition by product_name)>0 then 'Above_avg'
     when currunt_sales-avg(currunt_sales) over(partition by product_name)<0 then 'Below_avg'
    else 'avg'
end  Avg_chang,
lag(currunt_sales) over(partition by product_name order by order_year) as py_sales,
currunt_sales-lag(currunt_sales) over(partition by product_name order by order_year) as diff_py,
case when currunt_sales-lag(currunt_sales) over(partition by product_name order by order_year)>0 then 'Increase'
     when currunt_sales-lag(currunt_sales) over(partition by product_name order by order_year)<0 then 'Decrease'
    else 'no change'
end  Avg_chang
from yearly_product_sales
order by product_name,order_year

--which catgories contribute the most to overall sells
with category_sales as(
select 
category,
sum(sales_amount) as total_sales
from [gold.fact_sales] f
left join [gold.dim_products] p
on f.product_key = p.product_key
group by category)

select
category,
total_sales,
sum(total_sales) over() over_all_sales,
concat(round(cast(total_sales as float) /sum(total_sales) over() *100 , 2 ), '%') as percentage_of_total
from category_sales 
order by total_sales desc

--segment product into cost  range and
-- count how many product fall into each segments
with product_segments as (
select 
product_key,
product_name,
cost,
case when cost<100 then 'Below-100'
     when cost between 100 and 500 then '100-500'
     when cost between 500 and 1000 then '500-1000'
     else 'Above-1000'
end cost_range

from [gold.dim_products])
select
cost_range,
count(product_key) as total_product
from product_segments
group by cost_range
order by total_product desc

-- data segments--

--group customer into three category based on their spending behaviour
--vip - customer at least 12 months of history and spending more thean 5000
-- regular - customer at least  12 months of history and spending 5000 and less 
-- new - customer with a lifesapn  12 months or less of history
  -- and find the total number of customer of each group
with customer_spending as (
  select
  c.customer_key,
  sum(f.sales_amount) as total_spending,
  min(f.order_date) as fist_order,
  max(f.order_date) as last_order,
  DATEDIFF(month,min(order_date),max(order_date)) as lifespan
  from [gold.fact_sales] f
  left join [gold.report_customers] c
  on f.customer_key = c.customer_key
  group by c.customer_key
  )
  select
  customer_segment,
  count(customer_key) as total_customer
  from
  (
  select 
  customer_key,
  total_spending,
  lifespan,
  case when lifespan >=12 and total_spending >=5000 then 'vip'
       when lifespan >=12 and total_spending <=5000 then 'Regular'
       else 'new'
end customer_segment
  from customer_spending)t
  group by customer_segment
  order by total_customer desc