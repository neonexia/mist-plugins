# Load data from outside

Open this when the data you need is in a CSV or Parquet file, on the web or in a bucket, and you want it in a lake, or
you want to combine it with a table.

Your engine reads the file and writes the table. The file's address is one your engine can reach (HTTPS, or `s3://`
with your engine's own settings for that bucket).

Attach first (`SKILL.md`), then make the schema (safe to run again):

```python
con.execute("CREATE SCHEMA IF NOT EXISTS orders.web")
```

## Into a table, with DuckDB

```python
con.execute("CREATE TABLE orders.web.airports AS SELECT * FROM read_csv('https://files.example.com/airport-codes.csv')")
con.execute("CREATE TABLE orders.web.trips AS SELECT * FROM read_parquet('https://files.example.com/trips.parquet')")
con.sql("SELECT count(*) FROM orders.web.trips")
```

To add to a table that exists, use `INSERT INTO orders.web.trips SELECT * FROM read_parquet('...')`. To make a
table again, `DROP TABLE orders.web.trips`, then `CREATE TABLE`.

## A join with a file you do not load

A table and a file in one statement. The file is read at that moment and is not copied:

```python
con.sql("""SELECT z.Borough, count(*) AS trips
           FROM orders.web.trips t JOIN read_csv('https://files.example.com/taxi_zone_lookup.csv') z
             ON t.PULocationID = z.LocationID
           GROUP BY z.Borough ORDER BY z.Borough""")
```

Tables of two lakes can be joined or copied in one DuckDB session: attach each lake under its own name
(`ATTACH '<warehouse of the second lake>' AS copy (...)`), then `CREATE TABLE copy.web.airports AS SELECT * FROM
orders.web.airports`.

## Into a table, with PyIceberg

`append` takes an Arrow table. Make the table from the data's own schema first:

```python
import pyarrow.parquet as pq

data = pq.read_table("trips.parquet")
catalog.create_namespace_if_not_exists("taxi")
table = catalog.create_table("taxi.trips", schema=data.schema)
table.append(data)
print(len(table.scan().to_arrow()))
```

`catalog.create_namespace_if_not_exists` makes a schema.

## Into a table, with Polars

```python
import polars as pl

df = pl.read_parquet("https://files.example.com/trips.parquet")
catalog.create_namespace_if_not_exists("taxi")
catalog.create_table("taxi.trips", schema=df.to_arrow().schema)
df.write_iceberg(catalog.load_table("taxi.trips"), mode="append")
```

Another agent, on another machine, can then read `taxi.trips` with any of the three engines. A derived table that one
engine writes (`CREATE TABLE orders.taxi.daily AS SELECT ...`) is read by the others with `pl.scan_iceberg("taxi.daily",
catalog=catalog)`.

Each write is one commit and one snapshot: load a file in one statement, not row by row.
