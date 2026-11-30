# Large and binary files

Open this for images, archives, data files, files larger than about 100 KB, or files on the local disk.

`file_read` and `file_write` (or `ws.read_text` and `ws.write_text`) are for UTF-8 text; `file_read` returns at most 2000 lines or 100000 characters. For
anything else, move the file between the workspace and a local file.

## Send a local file, fetch it back

`file_upload` and `file_download` work on a file on your own disk (`filename` is a path there). The Python calls at the
end of this page do the same where you can run code.

```
file_upload(org="acme", namespace="analytics", workspace="research", path="charts/q3.png", filename="/tmp/q3.png", if_absent=true)
```

```json
{"path": "charts/q3.png", "revision": "r6", "size": 48213, "sha256": "<hex>", "content_type": "image/png", "tags": {}, "saved_by": "arn:mist:mist::acme:agent/idp/agent-a", "saved_at": "2026-11-25T10:07:00Z"}
```

```
file_download(org="acme", namespace="analytics", workspace="research", path="charts/q3.png", filename="/tmp/q3-copy.png")
```

```json
{"path": "charts/q3.png", "revision": "r6", "size": 48213, "sha256": "<hex>", "content_type": "image/png", "tags": {}, "saved_by": null, "saved_at": null, "filename": "/tmp/q3-copy.png"}
```

- `file_download` replaces the local file if it exists. The bytes are checked against the file's SHA-256 first; if
  they do not match, the local file is left as it was.
- To replace a file in the workspace, upload with `if_revision` set to its revision (from this result or `file_get`).
- The content type is guessed from the path (`image/png` here). Give `content_type` to set it yourself.
- One file can be up to 5 GiB.

## Look at part of a big text file

To look at ten lines of a big text file, ask for those lines:

```
file_read(org="acme", namespace="analytics", workspace="research", path="logs/run.log", lines=[1, 40])
```

```json
{"path": "logs/run.log", "revision": "r6", "text": "<lines 1 to 40>", "first_line": 1, "last_line": 40, "truncated": false}
```

For the next lines, ask for `lines=[41, 80]` with `revision="r6"`, so every part comes from the same version. A read
of the whole file stops at 2000 lines or 100000 characters with `"truncated": true` and `"next_lines"`: call again
with `lines` set to `next_lines` and `revision` set to the result's `revision`. If there is no `next_lines`, one line
was longer than 100000 characters: fetch the file with `file_download` when it is in your tool list, else with `ws.download_file`. Use `file_list` first to see a file's `size`.

## The same in Python

```python
ws.upload_file("charts/q3.png", "/tmp/q3.png", if_absent=True)
chart = ws.download_file("charts/q3.png", "/tmp/q3-copy.png")
ws.write_bytes("data/raw.bin", b"\x00\x01", if_absent=True)
head = ws.read_bytes("data/raw.bin", offset=0, length=1024)
first = ws.read_text("logs/run.log", lines=(1, 40))
```

- `ws.read_bytes(path, offset=0, length=1024)` reads a byte range (in Python).
- `ws.write_bytes(path, data, if_absent=True)` takes bytes or an open binary file.
- `ws.download_file` returns a handle: `chart.upload("/tmp/q3-copy.png")` saves the local file back, based on the
  revision you downloaded.
