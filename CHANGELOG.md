# Changelog

Newest first. The version is `galaxy.yml`'s; each lab installs the collection at a commit, so a change that
alters a role's variables or behaviour also says so here.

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
