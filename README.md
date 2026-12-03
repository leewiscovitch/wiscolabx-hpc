# wiscolabx-hpc

The Ansible collection `wiscolabx.hpc`: roles that build a small Slurm cluster to learn HPC administration on,
with every value they put into Slurm's config explained (`docs/config.md`). It holds no value of any one
environment: names, addresses, keys and the directory come in as variables.

Written for a home lab (three small VMs on Proxmox, laptops as compute nodes); a later project builds the same in
AWS (`docs/aws.md` maps each piece).

**Status:** the roles `laptop_server`, `wg_mesh`, `hpc_storage`, `hpc_mounts` so far; the rest come one at a time,
each with its `README.md` (`CHANGELOG.md`).

## The cluster

The names and addresses here are examples:

```
                       VMs (the servers' network)                     compute nodes
              ┌───────────┬───────────┬───────────┐    ┌───────────┬───────────┬───────────┐
              │    ctl    │   login   │    fs     │    │   node1   │   node2   │   node3   │
              │ slurmctld │ users log │ NFS:      │    │  slurmd   │  slurmd   │  slurmd   │
              │ slurmdbd  │ in, submit│ homes,    │    │           │           │           │
              │ MariaDB   │ jobs      │ /opt/apps │    │           │           │           │
              └─────┬─────┴─────┬─────┴─────┬─────┘    └─────┬─────┴─────┬─────┴─────┬─────┘
 the mesh ══════════╪═══════════╪═══════════╪════════════════╪═══════════╪═══════════╪═══ 198.51.100.0/24
 (Slurm, NFS, MPI)  │           │           │                │           │           │
 the way in ────────┴───────────┴───────────┴────────────────┴───────────┴───────────┴─── 192.0.2.0/24
 (SSH, Ansible, the directory, DNS, time, packages)
```

- **Two networks.** The machines' own addresses are the way in, and keep working when the cluster's network is
  broken. A WireGuard mesh, every member a peer of every other, carries Slurm and NFS: Slurm names each node by
  its mesh address
- **Users** from a directory (Active Directory through SSSD), the same id on every machine; homes on the file
  server, mounted on demand so a login or a boot never waits for it. The admin user is local
- **Slurm** from the distribution's packages: munge, cores and memory handed out (`cons_tres`) with backfill,
  jobs held by cgroup v2, accounting in MariaDB through `slurmdbd`, fair-share priority, two overlapping
  partitions (`compute`, and a short `debug`)

## Install

From git at a pinned commit, in your `requirements.yml`:

```yaml
collections:
  - name: https://github.com/leewiscovitch/wiscolabx-hpc.git
    type: git
    version: <commit>
```

```
ansible-galaxy collection install -r requirements.yml
```

## Tests

`./test`: no lab's values in the repo, `ansible-lint`, and each role's templates rendered offline with made-up
values (`AGENTS.md` "Tests").

## Licence

MIT (`LICENSE`).
