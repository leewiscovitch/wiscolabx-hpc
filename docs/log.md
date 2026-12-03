# Log

Newest first. Each entry: what was done, what's next.

## 2026-12-03: the empty collection

- **Done:** `galaxy.yml` (`wiscolabx.hpc` 0.1.0), `meta/runtime.yml`, `AGENTS.md` (the rules), `README.md` (the
  cluster with made-up names), `LICENSE` (MIT), `CHANGELOG.md`, `./test` (passes), `tests/no_values_test.sh`
  (seen to fail on a planted file with four kinds of value, then pass), `tests/render.yml` (no case yet),
  `docs/aws.md` (the map), `docs/config.md` (its head)
- **The values test lets through** the collection's own name (`wiscolabx-hpc`, `wiscolabx.hpc`, galaxy's
  namespace line), its address on GitHub and its author's name, taken out of a line before it is looked
  at: they must appear, and a line with one of them and a value is still a hit

Next: the first roles come with the lab's tasks: `wg_mesh` first (the mesh), then storage, munge and the Slurm
daemons.
