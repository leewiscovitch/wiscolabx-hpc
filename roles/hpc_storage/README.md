# Role `hpc_storage`

An NFSv4 file server on one data disk, for a small cluster's homes and shared software: the file system (made only
on an empty disk), the mount, the folders, the exports (`root_squash` always), and a home for each member of a
group, made by a timer on the server itself.

Why the homes are made here: a client's root is `nobody` on the share (`root_squash`), so `pam_mkhomedir` on a
client cannot make a home owned by the user. The server is in the same directory (SSSD, LDAP) as the clients, so it
knows the users' ids and makes each home with them. Nothing is ever removed: a user who leaves the group keeps the
folder until somebody deletes it by hand.

## Variables

| Variable | Default | What |
|---|---|---|
| `hpc_storage_device` | required | the data disk by a stable name (`/dev/disk/by-id/...`); a bare `/dev/sdX` is refused |
| `hpc_storage_fstype` | `ext4` | made on an empty disk; expected on a used one (another type stops the role) |
| `hpc_storage_mount` | `/srv/hpc` | where the disk is mounted; every export and the homes' root are below it |
| `hpc_storage_dirs` | `[]` | folders made on the disk: `[{path, owner, group, mode}]` |
| `hpc_storage_exports` | required | `[{path, clients, options}]`: clients a list of addresses or networks (no `*`), options a list; `root_squash` is added, `no_root_squash` refused |
| `hpc_storage_nfs3` | `false` | `false`: NFSv4 only (nfsd's `vers3=n`) |
| `hpc_storage_home_group` | `""` | the group whose members get a home; empty: no script, no timer |
| `hpc_storage_home_root` | `""` | where the homes are made (below `hpc_storage_mount`) |
| `hpc_storage_home_interval` | `5min` | how often the timer runs (it also runs once a minute after a boot) |

What the values mean in the files: `docs/config.md` "Storage".

## What it writes

- `/etc/fstab`: a block `hpc_storage (Ansible)`, the disk's line (`nofail`: a boot goes on without it)
- `/etc/systemd/system/nfs-server.service.d/hpc-storage.conf`: `RequiresMountsFor=` the disk's mount: nfsd never
  exports the empty folder under it
- `/etc/nfs.conf.d/hpc-storage.conf`: the versions; `/etc/exports.d/hpc-storage.exports`: the exports
- `/usr/local/sbin/hpc-mkhomes` (`files/mkhomes.sh`), `hpc-mkhomes.service` and `.timer`

## By hand

```
DISK=/dev/disk/by-id/<the data disk>
sudo blkid -p -o export "$DISK"; echo "exit $?"     # exit 2: nothing on it. Anything else: stop and look
sudo mkfs.ext4 -q "$DISK"                           # only after that exit 2
sudo mkdir -p /srv/hpc
echo "$DISK /srv/hpc ext4 defaults,nofail 0 2" | sudo tee -a /etc/fstab
sudo systemctl daemon-reload && sudo systemctl start srv-hpc.mount
sudo install -d -m 0755 /srv/hpc/home
sudo install -d -m 2775 -g <admins' group> /srv/hpc/apps

sudo apt-get install -y nfs-kernel-server
sudo mkdir -p /etc/exports.d /etc/nfs.conf.d /etc/systemd/system/nfs-server.service.d
printf '[nfsd]\nvers3=n\n' | sudo tee /etc/nfs.conf.d/hpc-storage.conf
printf '[Unit]\nRequiresMountsFor=/srv/hpc\n' | sudo tee /etc/systemd/system/nfs-server.service.d/hpc-storage.conf
sudo tee /etc/exports.d/hpc-storage.exports <<'END'
/srv/hpc/home <network>(rw,sync,no_subtree_check,root_squash)
/srv/hpc/apps <network>(rw,sync,no_subtree_check,root_squash)
END
sudo systemctl daemon-reload && sudo systemctl restart nfs-server
sudo exportfs -ra

sudo install -m 0755 files/mkhomes.sh /usr/local/sbin/hpc-mkhomes
sudo /usr/local/sbin/hpc-mkhomes <group> /srv/hpc/home    # once by hand; the timer from then on
```

Check: `sudo exportfs -v` (each path, its clients, `root_squash`); `sudo cat /proc/fs/nfsd/versions` (`-3 +4 +4.1
+4.2`); `ls -l /srv/hpc/home` (one folder per member, `drwx------`, the user's); `systemctl list-timers
hpc-mkhomes.timer`; `journalctl -u hpc-mkhomes` (`made ...` lines, or why not).

A disk that holds something the role refused (`already holds something else`): look at it first (`sudo blkid -p`,
`sudo lsblk -f`); only if it is meant to go, `sudo wipefs -a /dev/disk/by-id/<it>`, then run the role again.
