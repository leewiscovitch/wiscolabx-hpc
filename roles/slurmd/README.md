# Role `slurmd`

Slurm's node daemon on a compute node: the kernel's arguments when the node line needs them (`nosmt`), a drop-in
ordering the unit after the units given (the mesh, munge, the shares' automounts) and restarting it after a
failure, the package, `slurmd` running. Depends on `slurm_common` (`slurm.conf` and `gres.conf` are there before the
package, whose postinst starts slurmd at once). `munge` must run before it (its own role).

## Variables

| Variable | Default | What |
|---|---|---|
| `slurmd_after` | `[]` | units slurmd starts after and wants (`wg-quick@<mesh>.service`, `munge.service`, the automounts) |
| `slurmd_restart_sec` | `10` | `RestartSec=` of the drop-in's `Restart=on-failure` |
| `slurmd_kernel_args` | `[]` | added to the kernel's default command line (`/etc/default/grub.d/90-slurmd.cfg`, GRUB only); empty: no file |
| `slurmd_kernel_reboot` | `false` | reboot when the running kernel lacks one of them; `false`: the role says so and goes on |

Every value: `docs/config.md` "The daemons' units" and "The kernel's arguments".

## What it writes

- `/etc/default/grub.d/90-slurmd.cfg` (only with arguments), then `update-grub`
- `/etc/systemd/system/slurmd.service.d/after.conf`

## By hand

```
echo 'GRUB_CMDLINE_LINUX_DEFAULT="$GRUB_CMDLINE_LINUX_DEFAULT nosmt"' | sudo tee /etc/default/grub.d/90-slurmd.cfg
sudo update-grub && sudo reboot                            # then: grep -o nosmt /proc/cmdline
sudo mkdir -p /etc/systemd/system/slurmd.service.d
printf '[Unit]\nAfter=wg-quick@<mesh>.service munge.service <x>.automount\nWants=wg-quick@<mesh>.service munge.service <x>.automount\n\n[Service]\nRestart=on-failure\nRestartSec=10\n' \
  | sudo tee /etc/systemd/system/slurmd.service.d/after.conf
sudo apt-get install -y slurmd                             # starts it, with /etc/slurm/slurm.conf in place
sudo systemctl daemon-reload && sudo systemctl enable --now slurmd
slurmd -C                                                  # what slurmd finds itself (the node line's hardware part)
sinfo -N -l                                                # on the login machine: the node idle
```
