# Role `slurmctld`

Slurm's controller: a drop-in ordering the unit after the units given (the mesh; slurmdbd when it is beside it),
the package (with the commands, `slurm-client`), the state folder, `slurmctld` running. Depends on `slurm_common`
(`slurm.conf` is there before the package, whose postinst starts slurmctld at once). Run it after `slurmdbd`: at its
first start slurmctld adds the cluster to the accounting database itself.

## Variables

| Variable | Default | What |
|---|---|---|
| `slurmctld_after` | `[]` | units slurmctld starts after and wants (`wg-quick@<mesh>.service`, `slurmdbd.service`); empty: no drop-in |

Uses `slurm_common_state_dir` for the state folder. Every value: `docs/config.md` "Slurm" and "The daemons' units".

## What it writes

- `/etc/systemd/system/slurmctld.service.d/after.conf`
- the state folder (`slurm:slurm 0700`)

## By hand

```
sudo mkdir -p /etc/systemd/system/slurmctld.service.d
printf '[Unit]\nAfter=wg-quick@<mesh>.service slurmdbd.service\nWants=wg-quick@<mesh>.service slurmdbd.service\n' \
  | sudo tee /etc/systemd/system/slurmctld.service.d/after.conf
sudo apt-get install -y slurmctld                          # starts it, with /etc/slurm/slurm.conf in place
sudo install -d -o slurm -g slurm -m 0700 /var/lib/slurm/slurmctld
sudo systemctl daemon-reload && sudo systemctl enable --now slurmctld
scontrol ping                                              # Slurmctld(primary) at <name> is UP
sacctmgr -n show cluster format=cluster,controlhost,controlport   # the name, the mesh address, 6817
sinfo                                                      # the nodes unk or down until their slurmd runs
```
