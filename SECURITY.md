# Security policy

## Reporting a vulnerability

Please report a vulnerability in grep.metacpan.org or in this code **privately**:

- Preferred: GitHub private vulnerability reporting, on the
  [Security tab](https://github.com/metacpan/metacpan-grep-front-end/security/advisories/new) of
  this repository.
- Or by email to the CPAN Security Group, `cpan-security@security.metacpan.org`.

Do not open a public issue or pull request for a vulnerability.

Include the URL or code path, the steps to reproduce, and the impact you expect. A proof of concept
link is enough for a web issue.

## What happens next

- We confirm that we received the report, usually within three days.
- We fix it in private when the fix itself would reveal the issue, then deploy.
- We publish a GitHub security advisory once grep.metacpan.org runs the fix, and credit the reporter
  unless they ask us not to.

## Scope

grep.metacpan.org is the only supported deployment: it runs the latest `master`. The search results
show third-party CPAN code; a vulnerability in a CPAN distribution belongs to its author and to the
CPAN Security Group, not to this project.
