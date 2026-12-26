# People block: contributor listings

A people block has two settings beyond the shared resource block fields:

- **People to show**: everyone the viewer may see, or only contributors. A contributor is a person with an
  authorship on a page or post that this viewer can open, so a draft or private page never adds a name.
- **Order**: newest first (default) or by name. A name missing in the current language is taken from another.

The block allows up to 500 records, so one block can hold a full contributor index. Other resource blocks keep
their limit of 50. Both settings narrow or reorder `policy_scope(Person)`; they never widen it.

Code: `BetterTogether::Content::PeopleBlockListingHelper`.
