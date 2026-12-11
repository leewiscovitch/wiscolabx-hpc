# Role `slurm_common`

What every Slurm machine shares: the `slurm` user and group with fixed ids (before any package), and `/etc/slurm`
with `slurm.conf`, `cgroup.conf` and `gres.conf`, the same bytes on every machine. The daemons' roles (`slurmdbd`,
`slurmctld`, later `slurmd` and the client) depend on it.

The role keeps a checksum of the three files as the fact `slurm_common_checksum` and prints it; a play after the
roles can compare it across the machines (a node with another `slurm.conf` acts on its own copy).

## Variables

| Variable | Default | What |
|---|---|---|
| `slurm_common_cluster` | required | `ClusterName`: lower case, digits, `_` |
| `slurm_common_controller` | required | `{name, address}`: the controller's short host name and its mesh address |
| `slurm_common_accounting_host` | the controller's address | where slurmdbd is reached (`AccountingStorageHost`); never `localhost` |
| `slurm_common_state_dir` | `/var/lib/slurm/slurmctld` | slurmctld's `StateSaveLocation` |
| `slurm_common_nodes` | required | `[{name, address, line, gres}]`: name and mesh address, the hardware part of the `NodeName` line, optional `gres: [{name, type, file}]` |
| `slurm_common_partitions` | required | `[{name, nodes, max_time, default, priority_tier}]`: exactly one `default: true`; only nodes of the list |
| `slurm_common_slurmd_parameters` | `[]` | `SlurmdParameters`, comma-joined (`config_overrides`); empty: no line |
| `slurm_common_def_mem_per_cpu` | `0` | `DefMemPerCPU` (MB) for a job that asks no memory; `0`: no line (Slurm then gives it the whole node) |
| `slurm_common_priority_weight_fairshare` | `0` | `PriorityWeightFairshare`; `0`: no line, every priority weight stays 0 |
| `slurm_common_enforce_part_limits` | `""` | `EnforcePartLimits` (`ALL`, `ANY`, `NO`); empty: no line (Slurm's `NO`) |
| `slurm_common_priority_calc_period` | `0` | `PriorityCalcPeriod` (minutes); `0`: no line (Slurm's 5) |
| `slurm_common_licenses` | `[]` | `Licenses`: `[{name, count}]`, a name once, a count of 1 or more; empty: no line |
| `slurm_common_scheduler_parameters` | `[]` | `SchedulerParameters`, comma-joined; empty: no line |
| `slurm_common_accounting_store_flags` | `[]` | `AccountingStoreFlags`, comma-joined (`job_comment`: the job's comment kept in `sacct`); empty: no line |
| `slurm_common_communication_parameters` | `[]` | `CommunicationParameters`, comma-joined (`NoCtldInAddrAny`, `NoInAddrAny`: the daemons bind to the address the machine's name resolves to, not to all); empty: no line |
| `slurm_common_uid`, `slurm_common_gid` | `64030` | the package's own id for `slurm` |

The checks refuse: a node name or address twice, a node without its line, no default partition or two, a partition
naming a node that is not in the list, `localhost` as the accounting host, a bad licence. With `NoCtldInAddrAny` or
`NoInAddrAny`, the machine's name must resolve (`getent ahostsv4 $(hostname)`) to its Slurm address, the
controller's or its node's (`tasks/names.yml`): Ubuntu's `127.0.1.1 <name>` line would bind the daemons there. A
cluster of one machine is the controller with itself as its only node, at one address. Every value in the files:
`docs/config.md` "Slurm", "cgroup.conf", "gres.conf".

## What it writes

- the group and user `slurm` (system, no home, no shell)
- `/etc/slurm` (`root 0755`); `slurm.conf`, `cgroup.conf`, `gres.conf` (`root 0644`: no secret in them). A change
  restarts the Slurm daemons that run on the machine (`slurmctld`, `slurmd`; not one that is stopped)

## By hand

```
sudo groupadd --system --gid 64030 slurm
sudo useradd --system --uid 64030 --gid slurm --home-dir /nonexistent --no-create-home --shell /usr/sbin/nologin slurm
sudo install -d -m 0755 /etc/slurm
# write the three files (docs/config.md has each line), the same on every machine:
sudo install -m 0644 slurm.conf cgroup.conf gres.conf /etc/slurm/
sha1sum /etc/slurm/{slurm,cgroup,gres}.conf               # compare across the machines
getent ahostsv4 $(hostname)    # with NoInAddrAny / NoCtldInAddrAny: must print the Slurm address first
```
