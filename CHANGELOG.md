# Changelog

Newest first. The version is `galaxy.yml`'s; each lab installs the collection at a commit, so a change that
alters a role's variables or behaviour also says so here.

## 0.2.0 (2026-12-03)

- Role `laptop_server`: logind's lid action (`laptop_server_lid`, default `ignore`) in a drop-in, reloaded by
  SIGHUP; the sleep targets masked (`laptop_server_sleep: false`). Its render case `tests/render/laptop_server.yml`

## 0.1.0 (2026-12-03)

- The empty collection: metadata, the rules (`AGENTS.md`), the tests (`./test`: no lab's values, `ansible-lint`,
  the offline render with no case yet), the design's map to AWS (`docs/aws.md`), the config page's head
  (`docs/config.md`). No role yet
