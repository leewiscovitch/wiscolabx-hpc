# Changelog

Newest first. The version is `galaxy.yml`'s; each lab installs the collection at a commit, so a change that
alters a role's variables or behaviour also says so here.

## 0.9.0 (2026-12-10)

- Role `slurm_common`: `slurm_common_accounting_store_flags` (`AccountingStoreFlags=`), none by default. A lab that
  sets it restarts slurmctld and slurmdbd once

## 0.8.0 (2026-12-10)

- Role `slurm_common`: `slurm_common_licenses` (`Licenses=`), `slurm_common_scheduler_parameters`
  (`SchedulerParameters=`), `slurm_common_communication_parameters` (`CommunicationParameters=`), none by default.
  With `NoCtldInAddrAny` or `NoInAddrAny` the role checks that the machine's name resolves to its Slurm address
  (`tasks/names.yml`)
- Role `slurmdbd`: `slurmdbd_communication_parameters` (`CommunicationParameters=` in `slurmdbd.conf`); with
  `NoInAddrAny` the role checks that the name resolves to `slurm_common_accounting_host`
- A cluster of one machine (the controller its own only node) tested (`tests/render/slurm_common_one.yml`).
  `slurm_common_accounting_host` stays never `localhost`, also there: slurmdbd never listens on localhost alone

## 0.7.0 (2026-12-03)

- Role `slurm_accounts`: accounts and users added to the accounting database with `sacctmgr` when missing, never
  changed or removed (`slurm_accounts_accounts`, `slurm_accounts_users`, `slurm_accounts_organization`)
- Role `slurm_common`: `slurm_common_priority_weight_fairshare` (`PriorityWeightFairshare=`) and
  `slurm_common_priority_calc_period` (`PriorityCalcPeriod=`), `slurm_common_enforce_part_limits`
  (`EnforcePartLimits=`), none by default
- `tests/config_documented_test.sh`: every key of the rendered Slurm files has its heading in `docs/config.md`;
  `tests/render.yml` can keep the rendered files (`HPC_RENDER_KEEP`) for it

## 0.6.0 (2026-12-03)

- Role `slurmd` (depends on `slurm_common`): the kernel's arguments for GRUB (`slurmd_kernel_args`, e.g. `nosmt`;
  a reboot only with `slurmd_kernel_reboot`), a drop-in with the units it starts after (`slurmd_after`) and
  `Restart=on-failure` (`slurmd_restart_sec`), the package, `slurmd` running
- Role `slurm_client` (depends on `slurm_common`): Slurm's commands on the login machine
- Role `slurm_common`: `slurm_common_slurmd_parameters` (`SlurmdParameters=`, none by default),
  `slurm_common_def_mem_per_cpu` (`DefMemPerCPU=`, none by default)
- Role `slurm_common`: `ReturnToService=2` (was 1): a node that was switched off and on came back `down` with
  `Node unexpectedly rebooted`
- Render case `tests/render/slurmd.yml`; `slurm_common.yml` checks the new line

## 0.5.0 (2026-12-03)

- Role `munge`: the `munge` user with fixed ids (`munge_uid`, `munge_gid`, 450), the cluster's key decoded into
  `/etc/munge/munge.key` before the package (which would make its own), `munged` running. Required: `munge_key`
- Role `slurm_common`: the `slurm` user (64030, the package's own id) before any package; `slurm.conf`, `cgroup.conf`,
  `gres.conf` (each value in `docs/config.md`); the fact `slurm_common_checksum` for a comparison across machines; a
  changed file restarts the Slurm daemons that run. Required: `slurm_common_cluster`, `slurm_common_controller`,
  `slurm_common_nodes`, `slurm_common_partitions`
- Role `slurmdbd` (depends on `slurm_common`): MariaDB on `127.0.0.1` with its InnoDB values, the database and its
  user by SQL, `slurmdbd.conf` (0600), a drop-in so slurmdbd counts as started only once it listens. Required:
  `slurmdbd_db_password`
- Role `slurmctld` (depends on `slurm_common`): the units it starts after (`slurmctld_after`), the package, the
  state folder
- Render cases `tests/render/slurm_common.yml` (five bad clusters refused), `slurmdbd.yml` (also: `slurmdbd.conf`
  written 0600, `slurm`'s, never logged)

## 0.4.0 (2026-12-03)

- Role `hpc_storage`: an NFSv4 server on one data disk (a file system made only on an empty disk, `blkid -p`
  first; a stable device name required), the folders, the exports (`root_squash` added, `no_root_squash` and `*`
  refused), nfsd only with the disk mounted, NFSv3 off (`hpc_storage_nfs3`), and a home for each member of
  `hpc_storage_home_group` by a timer (`files/mkhomes.sh`, its test `tests/mkhomes_test.sh`). Required:
  `hpc_storage_device`, `hpc_storage_exports`
- Role `hpc_mounts`: NFSv4 shares as systemd automounts from fstab (`nofail`, `_netdev`, the mount timeout
  `hpc_mounts_timeout`, `x-systemd.after` for `hpc_mounts_after`). Required: `hpc_mounts_mounts`
- Render cases `tests/render/hpc_storage.yml`, `hpc_mounts.yml`

## 0.3.0 (2026-12-03)

- Role `wg_mesh`: one member of a WireGuard mesh (`wg-quick@<wg_mesh_interface>`, every other member a peer with
  its `/32`, `keepalive` per peer); a changed file applied by `wg syncconf`, no restart; refuses a duplicate name,
  address or key, a missing self, and a private key whose public half is not the member's. Required:
  `wg_mesh_address`, `wg_mesh_private_key`, `wg_mesh_members`. Its render case `tests/render/wg_mesh.yml`

## 0.2.0 (2026-12-03)

- Role `laptop_server`: logind's lid action (`laptop_server_lid`, default `ignore`) in a drop-in, reloaded by
  SIGHUP; the sleep targets masked (`laptop_server_sleep: false`). Its render case `tests/render/laptop_server.yml`

## 0.1.0 (2026-12-03)

- The empty collection: metadata, the rules (`AGENTS.md`), the tests (`./test`: no lab's values, `ansible-lint`,
  the offline render with no case yet), the design's map to AWS (`docs/aws.md`), the config page's head
  (`docs/config.md`). No role yet
