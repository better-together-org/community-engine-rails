# Profile page sections

The tabs of the community and person pages are listed once, in `BetterTogether::ProfileSections`. Each section has a
`key` (also the pane's DOM id), a label, a pane partial and a `visible` check that runs in the view. A page selects
the visible sections once and renders both the tabs and the panes from that list.

| Owner | Sections, in order |
|---|---|
| Community | `about`, `contact`, `members`, `roles-and-permissions`, `usage`, `pages`, `posts`, `events` |
| Person | `about`, `contact`, `calendar`, `host-app`, `pages`, `contributions`, `platforms`, `communities`, `permissions`, `agreements` |

`host-app` renders the override partials `people/_extra_person_tabs` and `people/_extra_person_tab_contents`.

## Adding a section from a host app

```ruby
Rails.application.config.to_prepare do
  BetterTogether::ProfileSections.register(:community, :venue,
                                           label: -> { t('venue.tab') },
                                           visible: ->(community) { community.venue? },
                                           pane: 'venues/tab', after: :about)
end
```

The pane partial receives `record` (and `community` or `person`). Its root element needs `id="<key>"`,
`role="tabpanel"`, `class="tab-pane fade"` and `aria-labelledby="<key>-tab"`. Registering a key again replaces it.

## Rule for stored layouts

Permission checks live in the section's `visible` proc. Any layout a steward saves may hide, rename or reorder
sections; it must never show one the check refuses.
