use blinkit_db;
select count(*) from blinkit_orders;
describe blinkit_orders; 
# *********************************** Section 1: Data Sanity & Overview ********************************************************************************
#-------- Q1. How many total orders are in our dataset, and what is the date range covered? -----
SELECT 
    COUNT(DISTINCT order_id) AS total_orders,
    COUNT(*) AS total_rows,
    MIN(order_date) AS start_date,
    MAX(order_date) AS end_date
FROM blinkit_orders; 
# ------Q2. What is the total GMV (revenue) year-wise, and how has it grown each year? -----
WITH yearly_gmv AS (
    SELECT 
        order_year,
        COUNT(DISTINCT order_id) AS total_orders,
        ROUND(SUM(grand_total), 2) AS total_gmv
    FROM blinkit_orders
    GROUP BY order_year
)
#Q3. What is the overall order status split (Delivered, Cancelled, Returned, Partial), and how is our delivery success rate trending each year?
# ---- Overall Order Status Split ----- 
SELECT 
    order_year,
    total_orders,
    total_gmv,
    LAG(total_gmv) OVER (ORDER BY order_year) AS prev_year_gmv,
    ROUND(
        ((total_gmv - LAG(total_gmv) OVER (ORDER BY order_year)) / 
        LAG(total_gmv) OVER (ORDER BY order_year)) * 100, 2
    ) AS yoy_growth_pct
FROM yearly_gmv
ORDER BY order_year;
SELECT 
    order_status,
    COUNT(*) AS total_records,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS share_pct
FROM blinkit_orders
GROUP BY order_status
ORDER BY total_records DESC; 
#---- Yearly Delivery Success Rate ------
SELECT 
    order_year,
    COUNT(*) AS total_records,
    SUM(CASE WHEN order_status = 'Delivered' THEN 1 ELSE 0 END) AS delivered_orders,
    ROUND(
        SUM(CASE WHEN order_status = 'Delivered' THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2
    ) AS delivery_success_rate_pct
FROM blinkit_orders
GROUP BY order_year
ORDER BY order_year;
#********************************************************** Section 2: Where the Money Comes From ***********************************************************
#Q4. Which top 5 cities contribute the most to our total GMV, and what is their share in percentage? 
SELECT 
    store_city,
    ROUND(SUM(grand_total), 2) AS total_gmv,
    ROUND(
        SUM(grand_total) * 100.0 / SUM(SUM(grand_total)) OVER(), 
        2
    ) AS gmv_share_percentage
FROM blinkit_orders
WHERE order_status = 'Delivered'
GROUP BY store_city
ORDER BY total_gmv DESC
LIMIT 5;
SELECT 
    store_city,
    ROUND(SUM(grand_total), 2) AS total_gmv,
    ROUND(
        SUM(grand_total) * 100.0 / SUM(SUM(grand_total)) OVER(), 
        2
    ) AS gmv_share_percentage
FROM blinkit_orders
WHERE order_status = 'Delivered'
GROUP BY store_city
ORDER BY total_gmv ASC
LIMIT 5;
#Q5. Which dark stores are the top 10 performers by revenue, and which are the bottom 10 (underperformers)? 
SELECT 
    store_id,
    store_city,
    store_zone,
    COUNT(order_id) AS total_orders,
    ROUND(SUM(grand_total), 2) AS total_revenue
FROM blinkit_orders
WHERE order_status = 'Delivered'
GROUP BY store_id, store_city, store_zone
ORDER BY total_revenue DESC
LIMIT 10; 
#bottom 10 (underperformers)? 
SELECT 
    store_id,
    store_city,
    store_zone,
    COUNT(order_id) AS total_orders,
    ROUND(SUM(grand_total), 2) AS total_revenue
FROM blinkit_orders
WHERE order_status = 'Delivered'
GROUP BY store_id, store_city, store_zone
ORDER BY total_revenue ASC
LIMIT 10; 
#Q6. Which pincode areas have the highest order volume, and what is the average order value there? 
SELECT 
    customer_pincode,
    store_city,
    COUNT(order_id) AS total_orders,
    ROUND(AVG(grand_total), 2) AS avg_order_value
FROM blinkit_orders
WHERE order_status = 'Delivered'
GROUP BY customer_pincode, store_city
ORDER BY total_orders DESC
LIMIT 10; 
#----------------------------------------------------------Section 3: When Do Customers Order ------------------------------------------------------- 
#Q7. What are the peak hours of the day for orders, and how does the pattern differ on weekdays vs weekends?  
SELECT 
    order_hour,
    COUNT(CASE 
        WHEN order_day_of_week IN ('Saturday', 'Sunday', 'Sat', 'Sun') THEN order_id 
    END) AS weekend_orders,
    COUNT(CASE 
        WHEN order_day_of_week NOT IN ('Saturday', 'Sunday', 'Sat', 'Sun') THEN order_id 
    END) AS weekday_orders,
    COUNT(order_id) AS total_orders
FROM blinkit_orders
GROUP BY order_hour
ORDER BY total_orders DESC; 
#Q8. Which month of the year gives us the highest GMV, and which festive months show clear spikes? 
SELECT 
    order_month,
    order_month_name,
    COUNT(order_id) AS total_orders,
    ROUND(SUM(grand_total), 2) AS monthly_gmv,
    ROUND(
        SUM(grand_total) * 100.0 / SUM(SUM(grand_total)) OVER(), 
        2
    ) AS gmv_share_percentage
FROM blinkit_orders
WHERE order_status = 'Delivered'
GROUP BY order_month, order_month_name
ORDER BY monthly_gmv DESC; 
#Q9. What is the weekend effect — how much more do we sell on Fri-Sat-Sun compared to Mon-Thu? 
WITH sales_comparison AS (
    SELECT 
        CASE 
            WHEN order_day_of_week IN ('Friday', 'Saturday', 'Sunday', 'Fri', 'Sat', 'Sun') THEN 'Weekend (Fri-Sun)'
            ELSE 'Weekday (Mon-Thu)'
        END AS day_group,
        COUNT(order_id) AS total_orders,
        ROUND(SUM(grand_total), 2) AS total_sales,
        ROUND(AVG(grand_total), 2) AS avg_order_value
    FROM blinkit_orders
    WHERE order_status = 'Delivered'
    GROUP BY day_group
)
SELECT 
    day_group,
    total_orders,
    total_sales,
    avg_order_value,
    ROUND(total_sales * 100.0 / SUM(total_sales) OVER(), 2) AS sales_share_percentage
FROM sales_comparison
ORDER BY total_sales DESC; 
#---------------------------------------------------------Section 4: How Customers Pay & Order ------------------------------------------------------------
#Q10. What is the payment method mix (UPI, COD, Card, etc.), and how has UPI adoption grown over the years?
# (Payment Method Mix)  
SELECT 
    payment_method,
    COUNT(order_id) AS total_orders,
    ROUND(COUNT(order_id) * 100.0 / SUM(COUNT(order_id)) OVER(), 2) AS order_share_percentage,
    ROUND(SUM(grand_total), 2) AS total_gmv
FROM blinkit_orders
GROUP BY payment_method
ORDER BY total_orders DESC; 
#(Yearly UPI Adoption Trend):
SELECT 
    order_year,
    COUNT(order_id) AS total_orders,
    COUNT(CASE WHEN payment_method = 'UPI' THEN 1 END) AS upi_orders,
    ROUND(
        COUNT(CASE WHEN payment_method = 'UPI' THEN 1 END) * 100.0 / COUNT(order_id), 
        2
    ) AS upi_adoption_percentage
FROM blinkit_orders
GROUP BY order_year
ORDER BY order_year ASC;

# Q11. Which delivery slot is most popular (10-min Express, Turbo, Scheduled), and what is the average delivery time per slot? 
SELECT 
    delivery_slot,
    COUNT(order_id) AS total_orders,
    ROUND(COUNT(order_id) * 100.0 / SUM(COUNT(order_id)) OVER(), 2) AS popularity_percentage,
    ROUND(AVG(delivery_time_mins), 2) AS avg_delivery_time_mins
FROM blinkit_orders
WHERE order_status = 'Delivered'
GROUP BY delivery_slot
ORDER BY total_orders DESC;

#Q12. What is the platform split between Android, iOS, and Web, and which platform users spend more per order? 
SELECT 
    platform,
    COUNT(order_id) AS total_orders,
    ROUND(COUNT(order_id) * 100.0 / SUM(COUNT(order_id)) OVER(), 2) AS platform_share_percentage,
    ROUND(SUM(grand_total), 2) AS total_revenue,
    ROUND(AVG(grand_total), 2) AS avg_spend_per_order
FROM blinkit_orders
WHERE order_status = 'Delivered'
GROUP BY platform
ORDER BY total_orders DESC; 
#----------------------------------------------------------Section 5: Customer Segmentation ------------------------------------------------------------
#Q13. How do the four user tiers (Bronze, Silver, Gold, Platinum) compare in terms of average order value, order frequency, and cancellation rate? 
SELECT 
    user_tier,
    COUNT(DISTINCT user_id) AS total_users,
    COUNT(order_id) AS total_orders,
    ROUND(COUNT(order_id) * 1.0 / COUNT(DISTINCT user_id), 2) AS avg_order_frequency,
    ROUND(AVG(CASE WHEN order_status = 'Delivered' THEN grand_total END), 2) AS avg_order_value,
    ROUND(
        COUNT(CASE WHEN order_status = 'Cancelled' THEN 1 END) * 100.0 / COUNT(order_id), 
        2
    ) AS cancellation_rate_percentage
FROM blinkit_orders
GROUP BY user_tier
ORDER BY avg_order_value DESC; 
#Q14. What percentage of our orders are from repeat customers vs first-time customers, and how has this changed year-on-year? 
SELECT 
    order_year,
    COUNT(order_id) AS total_orders,
    COUNT(CASE WHEN is_first_order IN (1, 'Yes', 'True', 'TRUE') THEN 1 END) AS first_time_orders,
    COUNT(CASE WHEN is_first_order IN (0, 'No', 'False', 'FALSE') THEN 1 END) AS repeat_orders,
    ROUND(
        COUNT(CASE WHEN is_first_order IN (1, 'Yes', 'True', 'TRUE') THEN 1 END) * 100.0 / COUNT(order_id), 
        2
    ) AS first_time_percentage,
    ROUND(
        COUNT(CASE WHEN is_first_order IN (0, 'No', 'False', 'FALSE') THEN 1 END) * 100.0 / COUNT(order_id), 
        2
    ) AS repeat_order_percentage
FROM blinkit_orders
GROUP BY order_year
ORDER BY order_year ASC;
#Q15. Who are our top 20 customers by lifetime GMV, and which cities/tiers do they belong to? 
CREATE INDEX idx_q15_master ON blinkit_orders (order_status, user_id, grand_total); 
WITH top_users AS (
    SELECT 
        user_id,
        COUNT(*) AS total_orders,
        SUM(grand_total) AS lifetime_gmv
    FROM blinkit_orders FORCE INDEX (idx_q15_master)
    WHERE order_status = 'Delivered'
    GROUP BY user_id
    ORDER BY lifetime_gmv DESC
    LIMIT 20
)
SELECT 
    t.user_id,
    ANY_VALUE(b.store_city) AS city,
    ANY_VALUE(b.user_tier) AS current_tier,
    t.total_orders,
    ROUND(t.lifetime_gmv, 2) AS lifetime_gmv
FROM top_users t
JOIN blinkit_orders b FORCE INDEX (idx_q15_master) 
    ON b.order_status = 'Delivered' AND t.user_id = b.user_id
GROUP BY t.user_id, t.total_orders, t.lifetime_gmv
ORDER BY t.lifetime_gmv DESC;
#------------------------------------------------------------------Section 6: Promo & Discount Analysis--------------------------------------------------
#Q16. Which promo codes are used most, and what is the average discount given per code?  
SELECT 
    promo_code,
    COUNT(order_id) AS times_used,
    ROUND(AVG(promo_discount), 2) AS avg_discount_given,
    ROUND(SUM(promo_discount), 2) AS total_discount_given
FROM blinkit_orders
WHERE promo_code IS NOT NULL 
  AND promo_code != '' 
  AND promo_code NOT IN ('None', 'NONE', 'N/A', 'NULL')
GROUP BY promo_code
ORDER BY times_used DESC;
#Q17. What percentage of our GMV is being lost to promo discounts and cashback, broken down by user tier?  
SELECT 
    user_tier,
    COUNT(*) AS total_orders,
    ROUND(SUM(grand_total), 2) AS total_gmv,
    ROUND(SUM(promo_discount), 2) AS total_promo_discount,
    ROUND(SUM(cashback_earned), 2) AS total_cashback,
    ROUND(
        (SUM(promo_discount) + SUM(cashback_earned)) * 100.0 / SUM(grand_total), 
        2
    ) AS gmv_lost_percentage
FROM blinkit_orders FORCE INDEX (idx_tier_promo)
WHERE order_status = 'Delivered'
GROUP BY user_tier
ORDER BY gmv_lost_percentage DESC;
#--------------------------------------------------------------Section 7: Operational Health------------------------------------------------------------------- 
#Q18. What are the top 5 reasons for cancellation and return, and which cities have the highest cancellation rates? 
#Top 5 Reasons :
SELECT 
    order_status,
    cancellation_return_reason,
    COUNT(*) AS total_cases,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(PARTITION BY order_status), 2) AS percentage_within_status
FROM blinkit_orders
WHERE order_status IN ('Cancelled', 'Returned')
  AND cancellation_return_reason IS NOT NULL
  AND cancellation_return_reason != ''
GROUP BY order_status, cancellation_return_reason
ORDER BY order_status, total_cases DESC;
#Cities with Highest Cancellation Rates:
SELECT 
    store_city,
    COUNT(*) AS total_orders,
    COUNT(CASE WHEN order_status = 'Cancelled' THEN 1 END) AS cancelled_orders,
    ROUND(
        COUNT(CASE WHEN order_status = 'Cancelled' THEN 1 END) * 100.0 / COUNT(*), 
        2
    ) AS cancellation_rate_percentage
FROM blinkit_orders
GROUP BY store_city
ORDER BY cancellation_rate_percentage DESC;

#Q19. What is the average delivery time by city and delivery slot, and which stores consistently deliver faster or slower than average?
#(By City & Delivery Slot):
SELECT 
    store_city,
    delivery_slot,
    COUNT(*) AS total_delivered_orders,
    ROUND(AVG(delivery_time_mins), 2) AS avg_delivery_time_mins
FROM blinkit_orders FORCE INDEX (idx_q19_delivery)
WHERE order_status = 'Delivered'
GROUP BY store_city, delivery_slot
ORDER BY store_city, avg_delivery_time_mins ASC; 
#(Faster vs Slower Stores): 
WITH overall AS (
    SELECT AVG(delivery_time_mins) AS company_avg
    FROM blinkit_orders FORCE INDEX (idx_q19_delivery)
    WHERE order_status = 'Delivered'
),
store_perf AS (
    SELECT 
        store_id,
        store_city,
        COUNT(*) AS total_orders,
        AVG(delivery_time_mins) AS store_avg
    FROM blinkit_orders FORCE INDEX (idx_q19_delivery)
    WHERE order_status = 'Delivered'
    GROUP BY store_id, store_city
)
SELECT 
    s.store_id,
    s.store_city,
    s.total_orders,
    ROUND(s.store_avg, 2) AS store_avg_time,
    ROUND(o.company_avg, 2) AS overall_avg_time,
    ROUND(s.store_avg - o.company_avg, 2) AS diff_from_avg,
    CASE 
        WHEN s.store_avg < o.company_avg THEN 'Faster than Average'
        ELSE 'Slower than Average'
    END AS performance_status
FROM store_perf s
CROSS JOIN overall o
ORDER BY diff_from_avg ASC;
#---------------------------------------------------------------Section 8: Growth & Trend-----------------------------------------------------------------
#Q20. What is the month-over-month GMV growth, and can we identify any month where growth stalled or reversed — and why (linked to cancellations, low promos, or city issues)? 
WITH monthly_metrics AS (
    SELECT 
        order_year,
        order_month,
        ANY_VALUE(order_month_name) AS month_name,
        COUNT(*) AS total_orders,
        ROUND(SUM(CASE WHEN order_status = 'Delivered' THEN grand_total ELSE 0 END), 2) AS monthly_gmv,
        ROUND(
            COUNT(CASE WHEN order_status = 'Cancelled' THEN 1 END) * 100.0 / COUNT(*), 
            2
        ) AS cancellation_rate_pct,
        ROUND(
            SUM(CASE WHEN order_status = 'Delivered' THEN promo_discount ELSE 0 END) * 100.0 / 
            NULLIF(SUM(CASE WHEN order_status = 'Delivered' THEN grand_total ELSE 0 END), 0), 
            2
        ) AS promo_discount_pct
    FROM blinkit_orders
    GROUP BY order_year, order_month
)
SELECT 
    order_year,
    order_month,
    month_name,
    total_orders,
    monthly_gmv,
    LAG(monthly_gmv) OVER (ORDER BY order_year, order_month) AS prev_month_gmv,
    ROUND(
        (monthly_gmv - LAG(monthly_gmv) OVER (ORDER BY order_year, order_month)) * 100.0 / 
        NULLIF(LAG(monthly_gmv) OVER (ORDER BY order_year, order_month), 0), 
        2
    ) AS mom_growth_pct,
    cancellation_rate_pct,
    promo_discount_pct
FROM monthly_metrics
ORDER BY order_year ASC, order_month ASC;
#----------------------------------------------------------------------------------------------------------------------------------------------------------------------
 

