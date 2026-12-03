# The config, every value explained

Each value the roles put into a Slurm file (`slurm.conf`, `cgroup.conf`, `slurmdbd.conf`, `gres.conf`) and into
the files around it (munge, the mesh, the NFS exports), one entry each. A value that is not here is not set: Slurm's
default stands, and `scontrol show config` shows it. A value nobody can explain is not set.

Grown with the roles; none yet.

## How an entry reads

### `Name=value` (file, role)

- **Does:** what Slurm does with it
- **Why this value:** why here, and what the usual other choices are
- **When it is wrong:** what breaks, and how it looks (the error, the node's state, the log line)
- **Where it shows:** the command or file that tells what is in force (`scontrol show config | grep Name`, a log
  line at start)

## The files

| File | Written by | On |
|---|---|---|
| (none yet) | | |
