# Role `munge`

MUNGE, Slurm's authentication, on one machine of the cluster: the `munge` user and group with fixed ids, the
cluster's one key, the package, `munged` running. Every machine that runs a Slurm daemon or a Slurm command needs it
(the controller, the login node, the compute nodes; not the file server).

The key comes in as a variable and is written **before** the package: the package's postinst makes a new key of its
own when it finds none (`mungekey -c`), and that key would differ on every machine.

## Variables

| Variable | Default | What |
|---|---|---|
| `munge_key` | required, a secret | the cluster's key, base64 on one line (`head -c 1024 /dev/urandom \| base64 -w0`), at least 32 bytes decoded |
| `munge_uid`, `munge_gid` | `450` | the ids, the same on every machine |

What the key means and what goes wrong: `docs/config.md` "MUNGE".

## What it writes

- the group and user `munge` (system, no home, no shell)
- `/etc/munge` (`munge:munge 0700`), `/etc/munge/munge.key` (`munge:munge 0400`, the decoded bytes; replaced only
  when they differ, then `munged` restarted)

## By hand

```
sudo groupadd --system --gid 450 munge
sudo useradd --system --uid 450 --gid munge --home-dir /nonexistent --no-create-home --shell /usr/sbin/nologin munge
sudo install -d -o munge -g munge -m 0700 /etc/munge
# the key: made once, on one machine or off them all, then copied to every machine the same way
head -c 1024 /dev/urandom | base64 -w0 > key.b64          # keep it with the secrets, then:
base64 -d key.b64 | sudo install -o munge -g munge -m 0400 /dev/stdin /etc/munge/munge.key
sudo apt-get install -y munge                              # keeps the key it finds
sudo systemctl enable --now munge
munge -n | unmunge | grep STATUS                           # Success (0)
munge -n | ssh <another machine> unmunge | grep STATUS     # the same key there: Success (0)
sudo md5sum /etc/munge/munge.key                           # the same sum on every machine
```
