# Forgejo trial (ended 2026-11-27)

I tried [Forgejo](https://forgejo.org/), a self-hosted Git server, on the homelab cluster to answer one question: could it later be the main home for my private repositories? I decided to stay on GitHub and removed it the same day, before the planned two weeks were up. Built with AI assistance (Claude Code).

## What was tried

- Forgejo 15 (long-term support), rootless, with SQLite and a read-only root filesystem, on the home network only.
- A copy of one small private repository. GitHub stayed unchanged.
- Nightly encrypted backups to R2 with a copy on the second node. Forgejo was paused while its data was copied, through a request file that expired by itself, so the backup job needed no cluster access.

## What the tests showed

- The imported history downloaded back from Forgejo and passed `git fsck`.
- With that repository, backups restored from R2 and from the second node into a separate Forgejo. The restored repository passed `git fsck`, with the same head commit as GitHub. The pause was about 2 seconds.
- The first live backup failed: it required a folder that Forgejo creates only with its first repository, and the earlier tests had always pushed one first. Forgejo started again by itself, and the fix added tests for an empty server and for a missing repository.
- Never tested: signing in to a restored copy of the live server, whether the network policy blocked other traffic, automated checks (no runner was added), and longer-term use.

## Why GitHub

The goal behind the idea was not paying extra for GitHub Actions. That is better handled by configuring GitHub and moving jobs to the homelab's own runners, without taking on updates, backups and recovery for a Git server.

The code is in Git history: pull requests #247 to #253 and #255.
