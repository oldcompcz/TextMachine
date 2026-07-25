# Known original behaviours

The preservation build retains original behaviour, including cases a modern rewrite might change:

- text LOAD erases the current document before the external operation succeeds;
- page-number substitution has a two-character formatting workspace and is safe for `#` or `##` placeholders;
- the historical `Pics / Delete all` routine clears only half of the 32-entry picture table because of a 256-byte `LDIR` setup; a separate optional maintenance patch corrects it;
- several routines use self-modified operands as persistent state;
- printer backends relocate the live stack during raster output and rely on exact restoration;
- utility loading gives the document priority and rejects a utility when its top-of-memory placement would collide with text.

These behaviours are documented at the relevant source sites. The maintenance patch is never applied to the preservation outputs.
