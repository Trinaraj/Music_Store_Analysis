# Music_Store_Analysis
Data Analysis for Online Music Store using SQL
# Music Store Sales Analysis

**Status:** Completed. First built in August 2023. The original query file was lost, so the queries were rebuilt and rerun in December 2026.

**Field:** Business analytics

## Problem statement

An online music store has four years of sales spread over 11 related tables. The owner needs to know three things: which markets and products bring in the money, how much of the catalogue is not selling, and whether customers come back.

## Tools

PostgreSQL, pgAdmin 4 and SQL: joins, subqueries, common table expressions and window functions.

## Methodology

1. **Restore** the PostgreSQL backup and confirm that all 11 tables load.
2. **Check the data** before using it, by comparing every invoice total with the sum of its lines.
3. **Answer 12 business questions** in SQL, from simple totals to rankings, yearly growth and customer retention.
4. **Turn the results into advice** for the owner.

| Technique | Where |
|---|---|
| Aggregation, `GROUP BY`, `HAVING` | Q1, Q2, Q6 |
| Joins across two to four tables | Q3, Q4, Q5, Q6, Q8, Q9 |
| Subqueries, `NOT EXISTS` | Q6, Q7 |
| Common table expressions | Q8 to Q12 |
| Window functions: `RANK`, `LAG`, `NTILE`, running total, share of total | Q2, Q3, Q8 to Q11 |
| Self-join for year-on-year retention | Q12 |

## Verified results

The data covers 614 invoices and 4,757 invoice lines from January 2017 to December 2020. Every invoice total matches the sum of its lines (614 checked, 0 mismatches).

| Business question | Result | Query |
|---|---|---|
| Which markets matter most? | The USA brings in 22.1% of revenue. The top five countries bring in 57.9%. | Q2 |
| What sells? | Rock is 55.4% of units sold. Rock, Metal and Alternative & Punk together are 78.7%. | Q3 |
| Is the catalogue being used? | 1,697 of 3,503 tracks (48.4%) have never sold. | Q7 |
| Does revenue depend on a few big customers? | No. The top fifth of customers bring in 27.9% of revenue. | Q11 |
| Do customers come back? | Yes. Between 90.9% and 98.1% of each year's customers bought again the next year. | Q12 |
| Is the store growing? | No. Yearly revenue stayed between 1,138.50 and 1,221.66, and 2020 closed 5.3% below 2017. | Q10 |

## Business insights

1. **Look for growth in new customers or larger orders.** Of the store's 59 customers, 54 to 58 already buy every year, so there is little room left in bringing old customers back.
2. **Promote or trim the unsold half of the catalogue.** Start with the 213 tracks listed at 1.99. Only three have ever sold.
3. **Lead campaigns with Rock** in the five largest markets.
4. **Check the price list.** All 4,757 lines were billed at 0.99, including the three sales of tracks listed at 1.99.

## Database

```mermaid
erDiagram
    EMPLOYEE ||--o{ CUSTOMER : supports
    CUSTOMER ||--o{ INVOICE : places
    INVOICE ||--|{ INVOICE_LINE : contains
    TRACK ||--o{ INVOICE_LINE : "is sold in"
    ARTIST ||--o{ ALBUM : records
    ALBUM ||--o{ TRACK : includes
    GENRE ||--o{ TRACK : classifies
    MEDIA_TYPE ||--o{ TRACK : formats
    PLAYLIST ||--o{ PLAYLIST_TRACK : lists
    TRACK ||--o{ PLAYLIST_TRACK : "appears in"
```

## Reproduce the results

1. Install PostgreSQL 14 or later. The Windows installer includes pgAdmin 4.
2. Create an empty database called `music_store`.
3. Restore `Music_Store_database.sql` into it. The file is a PostgreSQL custom-format backup, so use **Restore** in pgAdmin, not the Query Tool. From a terminal:

   ```bash
   createdb -U postgres music_store
   pg_restore -U postgres --no-owner -d music_store Music_Store_database.sql
   ```

4. Open `music_store_queries.sql` in the Query Tool and run the queries one at a time.
5. Compare the output with the table above.

## Files

| File | Contents |
|---|---|
| `music_store_queries.sql` | Two data checks and twelve business questions, with comments |
| `Music_Store_database.sql` | PostgreSQL backup of the full database |
| `music store data/` | The same 11 tables as CSV files |

## Credits

The practice database comes from Rishabh Mishra's public [SQL music store project](https://github.com/rishabhnmishra/SQL_Music_Store_Analysis).

**Trinaraj Das** · [LinkedIn](https://www.linkedin.com/in/trinaraj-das-860ab023b)
