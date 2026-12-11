# Log

Newest first. Each entry: what was done, what's next.

## 2026-12-11: what the accounting keeps of a job (0.9.0)

- **Done:** `slurm_common_accounting_store_flags` (`AccountingStoreFlags=`), none by default; the render case
  written first and seen to fail; `docs/config.md` "AccountingStoreFlags", the role's README, the changelog
- **Seen in a lab** (one board, 25.11.2): `job_comment` set, slurmctld restarted (slurmdbd left running): a job's
  comment set by `scontrol update` while it was held came back from `sacct -o Comment`; jobs that ended before the
  change keep an empty comment
- **Next:** nothing planned here

## 2026-12-10: licences, scheduler and communication parameters, a cluster of one machine (0.8.0)

- **Done:** `slurm_common`: `slurm_common_licenses`, `_scheduler_parameters`, `_communication_parameters`;
  `tasks/names.yml` (with `NoCtldInAddrAny`/`NoInAddrAny`, the machine's name must resolve to its Slurm address);
  `slurmdbd`: `slurmdbd_communication_parameters`, and its name checked against the accounting address. Render case
  `tests/render/slurm_common_one.yml` (the controller its own only node), written first and seen to fail
- **Learnt from Slurm's code (25.11.2):** the "not on all addresses" switches bind to what `gethostname()` resolves
  to, not to the address in `SlurmctldHost=`/`NodeAddr=`; on Ubuntu that is `127.0.1.1` until `/etc/hosts` says
  otherwise. slurmdbd reads `CommunicationParameters` from `slurmdbd.conf` (its man page doesn't say so). So the
  accounting host stays never `localhost`, also on one machine (the lab's plan had asked for that; dropped, why above)
- `docs/config.md`: `CommunicationParameters`, `Licenses`, `SchedulerParameters`; "Not set" corrected

- **Seen in a lab** (one board, Ubuntu's 25.11.2): with the name resolving to the board's address, slurmctld
  (6817), slurmd (6818) and slurmdbd (6819) each listened there only, MariaDB on `127.0.0.1`, also after a reboot;
  the name check stopped the lab's dry run while the name still resolved to `127.0.1.1`, as meant. Licences
  (`Licenses` as the reason), a fifth job on `Resources`, holds and dependencies as Slurm's docs say

Next: nothing planned here; the lab's job runner builds on it.

## 2026-12-03: role `slurm_accounts`, fair share, `EnforcePartLimits` (0.7.0)

- **Done:** `slurm_accounts` (accounts and users by `sacctmgr -i`, only what `show assoc` lacks, never removes);
  `slurm_common`: `slurm_common_priority_weight_fairshare`, `_priority_calc_period`, `_enforce_part_limits`;
  `tests/config_documented_test.sh` (every rendered key has its heading; `tests/render.yml` keeps the files with
  `HPC_RENDER_KEEP`). Render cases first, seen to fail
- **Learnt in a lab:** with all priority weights 0 there is no fair share to see; Slurm accepts a job over its
  partition's `MaxTime` and leaves it pending for ever unless `EnforcePartLimits` is set
- `docs/config.md`: "Accounts", the three keys, fair share as seen (`sprio`, `sshare`)

## 2026-12-03: roles `slurmd`, `slurm_client` (0.6.0); `allow_ecores`, `DefMemPerCPU`, `ReturnToService=2`

- **Done:** `slurmd` (kernel arguments for GRUB with an optional reboot, a drop-in ordering it after the units given
  and restarting it after a failure, the package); `slurm_client` (the commands); `slurm_common`:
  `slurm_common_slurmd_parameters`, `slurm_common_def_mem_per_cpu`, `ReturnToService=2`. Render cases first, each
  seen to fail; the overrides in the render case through a fact (no duplicate keys)
- **Learnt in a lab:** slurmd keeps only a hybrid Intel chip's P-cores unless `SlurmdParameters=allow_ecores`
  (`slurmd -C` ignores it); with 1, `ReturnToService` leaves a node that was switched off and on `down`; a job with
  no `--mem` gets the whole node unless `DefMemPerCPU`
- `docs/config.md`: those three, the drop-in, the kernel's arguments
- In a lab: a node `idle`, jobs bound to cores, OOM, the GPU device fenced, a power cycle back by itself, the
  controller live-migrated with a job running. `./test`: all passed

Next: role `slurm_accounts`, `tests/config_documented_test.sh` (the lab's plan, Task 10).

## 2026-12-03: roles `munge`, `slurm_common`, `slurmdbd`, `slurmctld` (0.5.0), `docs/config.md`'s Slurm part

- **Done:** `munge` (fixed ids, the key written before the package, which would make its own); `slurm_common` (the
  `slurm` user at the package's 64030, `slurm.conf`, `cgroup.conf`, `gres.conf`, a checksum fact for comparing
  machines; its checks refuse five bad clusters); `slurmdbd` (MariaDB on `127.0.0.1`, the database by SQL,
  `slurmdbd.conf` 0600, the drop-in `ready.conf`); `slurmctld` (`slurmctld_after`, the state folder). Render cases
  first, each seen to fail; the `0600` check seen to bite on a `0644`
- **Fixed after the lab's first runs:** the checksum from the rendered text (a dry run has no file); the handler
  restarts only the active daemons (`try-restart` fails on a unit not installed); `SlurmctldPidFile` dropped (none
  written under `--systemd`), `MailProg=/usr/bin/true`; `ready.conf`: at a boot slurmctld started before slurmdbd
  listened and stayed unregistered five minutes
- `docs/config.md`: MUNGE, every key of `slurm.conf`, `cgroup.conf`, `gres.conf`, `slurmdbd.conf`, MariaDB's two
  InnoDB values, the two drop-ins, what is not set
- In a lab: the cluster registered, `scontrol ping` `UP`, a reboot of the controller clean, second run `changed=0`
- `./test`: all passed

Next: roles `slurmd` and the client, the first jobs (the lab's plan, Task 9).

## 2026-12-03: roles `hpc_storage` and `hpc_mounts` (0.4.0), `docs/config.md`'s storage

- **Done:** role `hpc_storage` (the disk, its mount, the folders, the exports, NFSv4 only, nfsd waiting for the
  disk, the homes' script and timer) and `hpc_mounts` (automounts from fstab). Tests first, each seen to fail:
  `tests/mkhomes_test.sh` (a fake `getent`: made 0700 with the ids, an existing home untouched, nothing removed,
  empty group fine, `../x` and `.hidden` refused, an unknown group an error) and the two render cases (four bad
  sets refused by the checks)
- **Fixed after the lab's first runs:** the handlers skip in a dry run before the server is installed; Ubuntu
  26.04 ships neither `/etc/exports.d` nor `/etc/nfs.conf.d` (the role makes them); the mount point is made only
  when missing and never chowned (with the automount on, the look mounts the share: root is `nobody` there)
- `docs/config.md`: the exports, `vers3=n`, the disk's line and nfsd's drop-in, the clients' options, what is not
  set (`hard`, a name)
- In a lab: a domain user's home made by the timer and mounted at login; root squashed; the mesh down on a client:
  `ssh` and `sudo` 0.2 s; the server off and the client rebooted: back in 41 s, a look into the share fails after
  15 s per attempt (uutils' `ls` makes two), the server back: answers at once. Second run `changed=0`
- `./test`: all passed

Next: role `munge` and the Slurm roles (the lab's plan, Task 8).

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
