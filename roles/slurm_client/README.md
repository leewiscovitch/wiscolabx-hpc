# Role `slurm_client`

Slurm's commands (`sbatch`, `srun`, `squeue`, `sinfo`, `sacct`, `scontrol`, ...) on a machine that runs no Slurm
daemon, the login machine: the package `slurm-client`. Depends on `slurm_common` (`slurm.conf` tells the commands
where the controller and slurmdbd are). `munge` must run before it (its own role): the commands sign with it.

No variables of its own.

## By hand

```
sudo apt-get install -y slurm-client
sinfo                                                      # the partitions and the nodes, from the controller
```
