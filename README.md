# Practice app

A practice project. It deploys nothing: its workflows only move tags and the `production` branch of this repository, and write one check.

| Workflow | What it does |
| --- | --- |
| `staging.yml` | On each push to `main`, moves the staging tag. By hand, it can also pretend a direct deploy to production. |
| `promote.yml` | Checks the commit staging has, waits for approval, records it as the next `approved/<n>` tag, waits again, and moves `production` to it. |
| `roll-back.yml` | Moves `production` back to an earlier `approved/<n>`, after approval. |
| `rollout.yml` | Writes a pretend rollout check on the commit. The other workflows start it. |

A dry run changes nothing. To have something new to promote, change `app/version.txt`.

## Settings

Repository variables (Settings, Secrets and variables, Actions). None is needed for a normal run.

| Variable | Values |
| --- | --- |
| `PRETEND_ROLLOUT` | `pass` (or not set), `fail`, `slow` (10 minutes), `never` |
| `PRETEND_DELETIONS` | `none` (or not set), or names with commas between them |
| `PRETEND_FAIL` | `none` (or not set), `deploy` |

## When you change something

- Keep the names of the workflows, jobs, tags and checks, and the words the scripts print: another program reads them.
- After a change to a workflow file, GitHub may refuse to let a workflow move a tag or `production` across it. Then move it once by hand.
- `tests/run.sh` tests the scripts on your own computer. It needs `git` and `bash`, and reaches no network.
