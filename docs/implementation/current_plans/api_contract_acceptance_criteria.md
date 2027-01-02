# API contract acceptance criteria

Each criterion has a spec that names its id.

| Story | Id | Criterion |
|---|---|---|
| Integrator | DOC-1 | Opens the documentation on any platform without signing in |
| | DOC-2 | "Try it out" calls that platform, and works after sign-in |
| | DOC-3 | Every endpoint shows its request, responses and errors |
| | DOC-4 | Every endpoint shows the authentication it needs |
| | DOC-5 | MCP tools are listed with access tier and arguments |
| Contributor | KEEP-1 | An API change without its contract update fails CI and names the endpoint |
| | KEEP-2 | A breaking change fails unless the pull request says why |
| | KEEP-3 | A response field the document does not declare fails |
| Member | SAFE-1 | Relationship routes follow the same access rules as the main endpoints |
| Host maintainer | HOST-1 | Host additions are documented and checked the same way |
| Operator | OPS-1 | The page works in a production-style boot under the response's security policy |
| | OPS-2 | Upgrading changes no other behaviour |
| Everyone | AL-1 | New views pass axe (WCAG 2.0 and 2.1, A and AA) |

DOC and AL criteria also have Capybara specs. KEEP, SAFE, HOST and OPS-2 have no screen.
