# Shared cache for public files

Files served at `/f/:id` and `/f/:id/download` from remote storage (S3, Garage) are kept on the app server's disk in
1 MB pieces. The first visitor to read a piece fetches it from storage; everyone after reads it from disk.
`BetterTogether::PublicFileCache` does this.

- Only files that are public (effective privacy public and released by content security) are cached. Private files
  are always read from storage and sent as `private, no-store`.
- `UploadPolicy#download?` and the release check still run on every request, so making a file private stops the
  cached copy being served at once.
- Deleting a file removes its pieces on the server that handled the deletion. Other servers drop theirs as they age
  out; they are never served, because the upload is gone.
- Local disk storage is not cached. Image and other Active Storage proxy routes are not covered.

## Settings

| Variable | Default | Meaning |
|---|---|---|
| `BTS_PUBLIC_FILE_CACHE_MB` | `2048` | Disk limit; `0` turns the cache off. The least recently read pieces go first. |
| `BTS_PUBLIC_FILE_CACHE_DIR` | `tmp/public_file_cache` | Where pieces are kept. |

The default folder is inside the app, so a container loses it on each deploy and refills as files are read. Mount a
volume there to keep it. Leave at least the limit plus 10% free on the disk.

## Browser cache

Public files also carry `Cache-Control: public, max-age=86400` and an entity tag, so a returning reader's browser
uses its own copy for a day and then asks only whether the file changed.
