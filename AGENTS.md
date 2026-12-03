# wiscolabx-hpc: instructions for AI agents and humans

Canonical instruction file for every agent working in this repo (Claude Code reads it via `CLAUDE.md`).

## What this is

The Ansible collection `wiscolabx.hpc`: the roles that build a small Slurm cluster to learn HPC administration
on, and the pages that explain it. Public. A lab that uses it installs it from git at a pinned commit and passes
all of its own values (names, addresses, keys, the domain) as role variables; the lab's repo holds those values,
its playbook, how its machines are made, and what was seen when it ran.

The cluster it is written for (`README.md` has the picture): a controller with the accounting database, a login
machine, a file server, and a few compute nodes, joined by a WireGuard mesh that carries Slurm and NFS. Users come
from a directory (Active Directory through SSSD; joining the domain is not this collection's, it belongs to the
directory's own roles). Ubuntu's packages first; Slurm built from source is a later step.

The aim is understanding as much as a working cluster: every value the roles set is explained
(`docs/config.md`), and every step can be done by hand from the docs.

## Rules

- **No value of any one lab.** No address, host name, domain, user name, key or URL of a real environment, as a
  default, in an example or in a comment. Each is a role variable. Examples use `example.test`, `192.0.2.x` for
  the machines' own network and `198.51.100.x` for the mesh. `tests/no_values_test.sh` refuses the lab's values
  (it lists what it looks for)
- **Every value the roles put into a Slurm file is on purpose and has its entry** in `docs/config.md`: what it
  does, why this value, what goes wrong, where it shows (`scontrol show config`, a log line). A value nobody can
  explain is not set: Slurm's default stands
- **Two networks, and the way in never depends on the cluster's.** The machines' own addresses carry SSH,
  Ansible, the directory, DNS, time and packages, and keep working with the mesh down and the file server off.
  The admin user is local with a local home. Slurm, NFS and later MPI use the mesh addresses only. No role binds
  anything of the first kind to the mesh
- **Role variables carry the role's name as prefix** (`slurm_common_cluster`, `wg_mesh_members`). A variable with
  no sensible general default is required: the role's first task is an `assert` naming it
- **Secrets come in as variables and are never logged** (`no_log: true` on every task that carries one). No
  secret in the repo, not even a made-up one that looks real
- **Every role can run twice with `changed=0`**: no key made anew, no daemon restarted on the second run. In
  check mode as far as the modules allow
- **Each role's `README.md`** lists its variables (required ones marked) and the steps by hand it stands for, in
  the commit that adds the role
- **Argument names from the current docs** (`ansible-doc <module>`), not from memory
- A change to a role's variables or behaviour gets a line in `CHANGELOG.md` and, when a lab must change its side,
  a new `version` in `galaxy.yml`

## Tests

`./test` before every commit; it must end `test: all passed`. It runs:

1. `tests/no_values_test.sh`: no lab's value in a tracked file
2. `ansible-lint`: the production profile (`.ansible-lint`)
3. `ansible-playbook tests/render.yml`: on this machine only, each role's templates rendered with made-up values
   into a temporary folder and the text asserted on. A role's case is `tests/render/<role>.yml`, written before
   the template and seen to fail first
4. `tests/mkhomes_test.sh`: role `hpc_storage`'s homes script, run against a fake `getent` in a temporary folder
5. `tests/config_documented_test.sh`: every key of the rendered Slurm files has a heading in `docs/config.md`

There is no CI. The real test is a lab's playbook against real machines, which that lab's repo records.

## Working here

- `docs/log.md`: what was done and what's next, newest first. Read its newest three entries first; a session's
  work ends with an entry at the top, committed and pushed
- `docs/config.md`: the annotated config (one entry per value set); `docs/aws.md`: each piece mapped to AWS
- Small commits about one thing, with the reason in the message. No force-push, no history rewrite
