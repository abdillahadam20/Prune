# Security Policy

Prune reads the whole disk and can delete files, so security problems matter here more than in most apps.

## Reporting a vulnerability

Please do **not** open a public issue for a security problem.

Report it privately through GitHub: open the **Security** tab of this repository and choose **Report a vulnerability**. If that option is not available, contact the maintainer through the contact details at <https://abdillahadam.vercel.app>.

Include what you found, how to reproduce it, and what an attacker could do with it.

You can expect a first reply within 7 days. Once a fix is released, you will be credited in the release notes unless you prefer not to be.

## What counts

- Anything that makes Prune delete, move or overwrite something the user did not confirm.
- Anything that sends data off the Mac.
- Ways for another app or a crafted folder or repository to make Prune run commands.

## Supported versions

Prune has not had a release yet. Once it does, only the latest release receives security fixes.
