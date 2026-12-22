# PDF reader block

`BetterTogether::Content::PdfReaderBlock` lets visitors read an uploaded PDF on the page. It offers **Read online**,
**Download** and, once open, **Full screen**. Editors choose the file, an optional name and an optional start page.

- The viewer is Mozilla's PDF.js, vendored by `bin/vendor_pdfjs` into `lib/better_together/pdfjs/` and served by
  `BetterTogether::PdfjsAssets` at `/bt-pdfjs/VERSION/` with its own content security policy.
- The file is read through `/f/:id`, so `UploadPolicy#download?` and the content security release apply.
  A visitor who may not see the file gets a short message instead of the reader.
- The viewer asks for the file in byte ranges and loads only the pages being read. See
  [Shared cache for public files](public_file_cache.md).
- On screens 700px wide or less, and without JavaScript, **Read online** opens the viewer in the whole window.
- A `#page-7` address on the page opens the reader at page 7.
- Opening the reader sends a `better_together:pdf_reader:open` DOM event that a host app can use for analytics.

To upgrade PDF.js, set the version and checksum in `bin/vendor_pdfjs`, run it, update
`BetterTogether::PdfjsAssets::VERSION` and delete the old folder.
