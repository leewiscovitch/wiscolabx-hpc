# Log

Newest first. Each entry: what was done, what's next.

## 2026-12-03: role `wg_mesh` (0.3.0), `docs/config.md`'s first part

- **Done:** role `wg_mesh`: one member of a full WireGuard mesh, `wg-quick@<wg_mesh_interface>`, every other member
  a `[Peer]` (`/32`, its endpoint, `keepalive` per peer in the list each member gets); a changed file applied by
  `wg syncconf` (the handler), never a restart. Its checks (`tasks/assert.yml`, also the test's): a name, an address
  or a key twice, this member missing or at another address; then on the member, before the file, the private
  key's `wg pubkey` against its `public_key`. Render case first, seen to fail (no template); four bad meshes each
  refused by the assertion meant for it (`tests/render/wg_mesh/refused.yml`, a folder of its own so `render.yml`
  does not take it for a case)
- **Fixed after the lab's first dry run:** the unit's task skips in a dry run that would install the tools (the
  unit does not exist yet)
- `docs/config.md`: the mesh's seven values, each with does / why / when wrong / where it shows
- In a lab: three VMs and a laptop (one behind a router that lets it out only), every pair 1420-byte pings, a
  reboot of two members back in about 33 s, second run `changed=0`
- `./test`: all passed. Seen and left: ansible-lint's warning on `meta/runtime.yml`'s `requires_ansible` (there
  before this role)

Next: role `munge` and the Slurm roles (the lab's plan, Task 8), after its domain and storage tasks.

## 2026-12-03: role `laptop_server` (0.2.0)

- **Done:** role `laptop_server`: logind's drop-in `50-laptop-server.conf` (the three lid keys, one value,
  `laptop_server_lid`, default `ignore`), reloaded by SIGHUP (a restart would end the login sessions); the five sleep
  targets masked (`laptop_server_sleep: false`). Its render case first, seen to fail (no role), then passing; its
  README with the steps by hand. No `meta/main.yml`: a role in a collection needs none, and an `author` there is a
  name the values test refuses
- `./test`: all passed

Next: the lab's first laptop runs it (its proof: the lid shut a minute, SSH answering); then `wg_mesh`.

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
