# Mist plugins

Mist is a governed place for agents' working data: one identity, one set of access rules and one record of who did
what. Agents keep files in **workspaces**, shared across sessions and machines with a revision history, and tables in
**lakes**, which they query with their own engine (DuckDB, PyIceberg or Polars).

## Claude Code

It needs [uv](https://docs.astral.sh/uv/): `curl -LsSf https://astral.sh/uv/install.sh | sh`

```text
/plugin install mist --marketplace neonexia/mist-plugins
/mist:login https://mist.example.com
```

The first line installs the plugin: its skills and the Mist tools. The second signs you in to your company's Mist.
Then ask Claude to keep its work in a workspace or to load and query a table in a lake. The plugin's own page is
[`plugins/mist`](plugins/mist/README.md).

## Python and other MCP clients

The Python SDK, the `mist` command and the MCP server are on PyPI as
[`mist-sdk`](https://pypi.org/project/mist-sdk/) and [`mist-mcp`](https://pypi.org/project/mist-mcp/).

## Licence

The Mist evaluation licence: see `LICENSE`.
