# Page block tabs

Any content block has an optional, translatable **Tab label**. On a page, a run of neighbouring blocks that have one
is shown as tabs, one per label; blocks with the same label share a tab. A run with a single label, and blocks without
one, render as usual. Blocks the viewer may not see are filtered out before grouping, so a hidden block never creates
a tab. Grouping is in `PagesHelper#page_block_groups`; the markup is `pages/_block_tabs`.

![Page block tabs flow](../diagrams/exports/png/page_block_tabs_flow.png)

Source: [`page_block_tabs_flow.mmd`](../diagrams/source/page_block_tabs_flow.mmd)
