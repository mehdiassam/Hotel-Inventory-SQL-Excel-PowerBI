# Hotel Inventory Management & Analytics System

This project is a practical inventory management and reporting system built for hotel operations (F&B / Économat, Housekeeping, Linen, and Maintenance). Drawing from day-to-day experience in hospitality stock control, I built it to connect operational tracking in Excel, relational data modeling in PostgreSQL, and visual reporting in Power BI.

## What It Solves
In a hotel environment, managing stock manually often leads to delayed reorders, untracked departmental consumption, and inaccurate cost valuation. This system centralizes inbound supplier deliveries and outbound departmental requests to:
- Track real-time stock levels and flag items hitting minimum thresholds (`ALERTE STOCK` / `RUPTURE`).
- Calculate inventory valuation dynamically using the Weighted Average Cost (**CMUP**) method in MAD.
- Monitor product expiration dates (`expiry_date`) to reduce waste in F&B and housekeeping supplies.
- Classify items using **ABC Analysis (Pareto)** so purchasing efforts focus on the products driving 80% of consumption costs.

## Tools Used
- **PostgreSQL 18:** Relational database schema, data integrity constraints, dynamic views, CTEs, and window functions.
- **Microsoft Excel:** Operational stock tracking workbook and automated calculations.
- **Power BI:** Interactive dashboard tracking KPIs, stock value, and departmental consumption.

## Database Structure (`hotel_stock_by_elmehdiassam.sql`)
The database consists of three core tables and two analytical views:

**Tables**
- `suppliers` — Supplier directory grouped by purchasing category.
- `items` — Product catalog covering 18 hotel references across 4 departments, including initial stock, minimum thresholds, unit costs (MAD), and expiration dates.
- `stock_movements` — Log of all physical flows (`IN` for supplier delivery notes, `OUT` for departmental consumption).

**Analytical Views**
- `v_stock_valuation` — Calculates current stock, CMUP (MAD), total stock value on hand, consumed value, and automated stock status alerts.
- `v_abc_analysis` — Uses SQL window functions (`SUM() OVER`) to segment inventory into Class A (top 80% of consumed value), Class B (next 15%), and Class C (remaining 5%).

## Business Queries (`queries.sql`)
The repository includes ready-to-run SQL queries covering daily operational checks:
1. Filtering items currently in low-stock alert status.
2. Summarizing total stock value and consumption by department category.
3. Breaking down outbound consumption costs by hotel service (Kitchen, Restaurant, Housekeeping, Maintenance).
4. Evaluating supplier delivery counts and total purchasing spend.
5. Identifying slow-moving or dead stock (excluding Linen) to optimize working capital.

## Files in This Repository
- `hotel_stock_by_elmehdiassam.sql` — PostgreSQL schema, sample data, and analytical views.
- `queries.sql` — Operational and financial SQL queries.
- `GESTION STOCK HOTEL by elmehdiassam.xlsx` — Excel inventory tracking workbook.
- `HotelStock_Dashboard_by_elmehdiassam.pbix` — Power BI dashboard file.

## Contact
**El Mehdi Assam**  
Stock Management & Supply Chain | SQL & Data Analytics  
- LinkedIn: [linkedin.com/in/el-mehdi-assam-8b474a2b5](https://www.linkedin.com/in/el-mehdi-assam-8b474a2b5/)  
- Website: [ma-servicesdigital.netlify.app](https://ma-servicesdigital.netlify.app)
