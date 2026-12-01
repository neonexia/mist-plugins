# Attach an engine

Open this to attach DuckDB, PyIceberg or Polars to a lake, or when the engine cannot verify Mist's certificate.

You need `lake.catalog_url` and `lake.warehouse` (`ns.lakes.get("orders")`), and your sign-in: the file named by
`MIST_IDENTITY_TOKEN_FILE`, else `AWS_WEB_IDENTITY_TOKEN_FILE`. If neither is set, stop and ask the person to run
`mist login` and set the variable it prints.

Your sign-in goes into the attach call and nowhere else: keep it out of everything you print, save, log or send.

## DuckDB

Install: `uv pip install duckdb` (or `pip install duckdb`).

```python
import os

import duckdb

con = duckdb.connect()
con.execute("LOAD iceberg; LOAD httpfs")
token_file = os.environ.get("MIST_IDENTITY_TOKEN_FILE") or os.environ["AWS_WEB_IDENTITY_TOKEN_FILE"]
token = open(token_file).read().strip()
con.execute(f"CREATE SECRET lake_token (TYPE iceberg, TOKEN '{token}')")
con.execute(f"ATTACH '{lake.warehouse}' AS orders (TYPE iceberg, SECRET lake_token, URI '{lake.catalog_url}')")
```

In a long session, a statement that answers "Authentication failed": run this block again (it opens a new
connection and attaches with the sign-in the file holds now). If it still fails, ask the person to run `mist login`.

A session that must run for hours without a person, when your environment gives you a client id, a client secret
and the identity provider's token address: attach with them instead. `OAUTH2_SCOPE 'profile'` is needed.

```sql
CREATE SECRET lake_secret (
    TYPE iceberg,
    CLIENT_ID '<client id>',
    CLIENT_SECRET '<client secret>',
    OAUTH2_SERVER_URI '<identity provider token address>',
    OAUTH2_SCOPE 'profile'
);
ATTACH '<lake.warehouse>' AS orders (TYPE iceberg, SECRET lake_secret, URI '<lake.catalog_url>');
```

A private certificate authority, before the `ATTACH`: DuckDB trusts only the file `ca_cert_file` names, so name one
file holding every CA DuckDB must trust: those in the file `MIST_CA_BUNDLE` names, plus the public ones (the system's
bundle with them added at the end):

```python
con.execute("SET ca_cert_file = '/path/to/all-cas.pem'")
```

## PyIceberg

Install: `uv pip install 'pyiceberg[pyarrow]'` (or `pip install 'pyiceberg[pyarrow]'`).

```python
import os

from pyiceberg.catalog import load_catalog

token_file = os.environ.get("MIST_IDENTITY_TOKEN_FILE") or os.environ["AWS_WEB_IDENTITY_TOKEN_FILE"]
token = open(token_file).read().strip()
catalog = load_catalog("lake", **{"type": "rest", "uri": lake.catalog_url, "warehouse": lake.warehouse, "token": token})
table = catalog.load_table("web.airports")
print(table.scan().to_arrow().num_rows)
```

With a client id and secret instead (the same three values as for DuckDB; `scope` is needed):

```python
catalog = load_catalog("lake", **{
    "type": "rest", "uri": lake.catalog_url, "warehouse": lake.warehouse,
    "credential": "<client id>:<client secret>",
    "oauth2-server-uri": "<identity provider token address>",
    "scope": "profile",
})
```

A private certificate authority: add `"ssl": {"cabundle": "<the CA file>"}` to the properties above, or set
`REQUESTS_CA_BUNDLE` to the file before you start.

A `table` object you loaded more than 15 minutes ago: call `table.refresh()` before you read or write through it, or
load it again with `catalog.load_table(...)`.

```python
table.refresh()
```

## Polars

Polars reads and writes lake tables through a PyIceberg catalog. Make `catalog` as above, then:

```python
import polars as pl

df = pl.scan_iceberg("web.airports", catalog=catalog).collect()
df.write_iceberg(catalog.load_table("web.airports_copy"), mode="append")
```

`write_iceberg` writes into a table that exists: make it first with `catalog.create_table("web.airports_copy",
schema=df.to_arrow().schema)`. Read a lake's table with `pl.scan_iceberg` and the table's name and the `catalog`, as
above. With a private certificate authority, set `SSL_CERT_FILE` to its file.

## When it fails

- `Forbidden` or 403 on attach: you may not use this lake. Ask the person to share it (the `mist` skill's `references/security.md`).
- 503 with a wait (`Retry-After`): the lake is briefly unavailable. Wait that many seconds and send the same call
  again.
