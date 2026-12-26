# Reporting a vulnerability

**Please don't open a public issue for a security problem.** Use GitHub's private
reporting instead: the **Report a vulnerability** button under this repository's
*Security* tab. Only the maintainers can read it.

Say what you did, what came out of it and what somebody could gain. A recording or a
request with its answer is worth more than a paragraph. Take tokens and private
addresses out first.

## What matters most here

The app holds the keys to other people's repositories, so these come first:

- a token that leaves the Keychain, or goes anywhere but the instance it belongs to
- a token or private content in a log, a cache that outlives signing out, or a screenshot in the app switcher
- sign-in through the browser: a redirect or a code that another app can take
- a link or a page of GitLab that makes the app do something you didn't ask for
- a commit or a merge that isn't what the screen has shown

Only the latest release is supported.
