# Role `hpc_mounts`

NFSv4 shares mounted as systemd automounts, from `/etc/fstab`: a share is mounted at the first look into its path,
never at boot, so neither a boot nor a login waits for the server. A look while the server does not answer fails
after `hpc_mounts_timeout` seconds instead of hanging.

## Variables

| Variable | Default | What |
|---|---|---|
| `hpc_mounts_mounts` | required | `[{src, path}]`: `src` is `<server address>:/<exported path>` (an address, not a name), `path` the mount point |
| `hpc_mounts_timeout` | `15` | seconds systemd gives a mount (`x-systemd.mount-timeout`) |
| `hpc_mounts_after` | `[]` | units each mount is ordered after (`x-systemd.after`), e.g. `wg-quick@<mesh>.service`: at a shutdown the share is let go before that network goes |

What the options mean: `docs/config.md` "Storage".

## By hand

```
sudo apt-get install -y nfs-common
sudo mkdir -p /hpc/home /opt/apps
sudo tee -a /etc/fstab <<'END'
<server>:/srv/hpc/home /hpc/home nfs4 x-systemd.automount,_netdev,nofail,x-systemd.mount-timeout=15,x-systemd.after=wg-quick@<mesh>.service 0 0
<server>:/srv/hpc/apps /opt/apps nfs4 x-systemd.automount,_netdev,nofail,x-systemd.mount-timeout=15,x-systemd.after=wg-quick@<mesh>.service 0 0
END
sudo systemctl daemon-reload
sudo systemctl start hpc-home.automount opt-apps.automount    # names: systemd-escape -p --suffix=automount <path>
ls /hpc/home                                                  # the first look mounts it
```

Check: `systemctl list-units --type=automount` (each `active (waiting)` or `(running)`); `findmnt /hpc/home` (an
`autofs` line, and an `nfs4` line once mounted, `vers=4.2`, `hard`).

A changed fstab line reaches an automount already mounted only when it is let go: `sudo systemctl stop
hpc-home.mount` (nobody using it: `sudo fuser -vm /hpc/home`), then `ls /hpc/home`.

The mount point is made once and never touched after: with the automount on, any look at it mounts the share, and
its owner and mode are the server's (root here is `nobody` there).
