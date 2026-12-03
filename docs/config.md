# The config, every value explained

Each value the roles put into a Slurm file (`slurm.conf`, `cgroup.conf`, `slurmdbd.conf`, `gres.conf`) and into
the files around it (munge, the mesh, the NFS exports), one entry each. A value that is not here is not set: Slurm's
default stands, and `scontrol show config` shows it. A value nobody can explain is not set.

Grown with the roles: the mesh (`wg_mesh`) and storage (`hpc_storage`, `hpc_mounts`) so far.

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
| `/etc/wireguard/<interface>.conf` | `wg_mesh` | every member of the mesh |
| `/etc/exports.d/hpc-storage.exports`, `/etc/nfs.conf.d/hpc-storage.conf`, the data disk's `/etc/fstab` line | `hpc_storage` | the file server |
| the shares' `/etc/fstab` lines | `hpc_mounts` | the login node and the compute nodes |

## The mesh (`/etc/wireguard/<interface>.conf`, role `wg_mesh`)

WireGuard reads `ListenPort`, `PrivateKey` and the `[Peer]` sections; `Address` and `MTU` are `wg-quick`'s, applied
to the interface when it comes up. `wg show <interface>` shows WireGuard's part, `ip addr show <interface>` and
`ip link show <interface>` the rest.

### `Address = <mesh address>/<mesh prefix>` (`wg_mesh_address`)

- **Does:** gives the interface its mesh address, and through the prefix a route to the whole mesh by the interface
- **Why this value:** one address per member from a range used nowhere else, the prefix the whole range's (`/24`),
  so one route covers every peer. Slurm and NFS are told these addresses (`NodeAddr=`, the mounts), never the
  machines' own: the cluster's traffic stays on the mesh, and the way in (SSH) never depends on it
- **When it is wrong:** an address another member also has: the role refuses it. A prefix that does not cover a
  peer: that peer has no route (`ping: connect: Network is unreachable`)
- **Where it shows:** `ip -br addr show <interface>`

### `ListenPort = <port>` (`wg_mesh_port`)

- **Does:** the UDP port WireGuard receives on
- **Why this value:** fixed and the same on every member, so a firewall rule can name it and each peer's
  `Endpoint` is `<its address>:<port>`. Not fixed, WireGuard picks a random port at every start
- **When it is wrong:** not the one in the others' `Endpoint`, or blocked between two members: no handshake
  (`wg show`: no `latest handshake` for that peer)
- **Where it shows:** `wg show <interface> listen-port`; `ss -ulpn | grep <port>`

### `MTU = 1420` (`wg_mesh_mtu`)

- **Does:** the largest packet the interface sends unfragmented
- **Why this value:** WireGuard adds 80 bytes at most (an IPv6 outer header 40, UDP 8, its own 32); 1500 - 80 =
  1420 fits any Ethernet path of 1500. NFS moves big blocks: a packet too big for the path is fragmented or lost
- **When it is wrong:** too high for the path: small pings answer, big ones and big transfers hang. Check with
  `ping -M do -s <MTU - 28> <peer>` (28: the ICMP and IP headers)
- **Where it shows:** `ip link show <interface>` (`mtu 1420`)

### `PrivateKey = <key>` (`wg_mesh_private_key`)

- **Does:** the member's identity; its public half (`wg pubkey`) is what every other member lists as its `PublicKey`
- **Why this value:** made once per member (`wg genkey`), kept as a secret outside the collection, never made anew
  by a run: a new key would cut the member off until every other member had its new public half
- **When it is wrong:** not the private half of the public key the others hold: no handshake with anyone, and
  WireGuard logs nothing. The role compares the two before it writes the file
- **Where it shows:** `wg show <interface> public-key` (the public half only)

### `[Peer] AllowedIPs = <peer's mesh address>/32`

- **Does:** both a filter and a route: packets to that address go to that peer, and packets from that peer are
  accepted only with that source
- **Why this value:** `/32`, the peer's one address: every member talks to every other directly (a full mesh, no
  hub), and no member can speak for another
- **When it is wrong:** two peers with overlapping ranges: the later one takes the addresses and the first goes
  silent. The role refuses an address twice
- **Where it shows:** `wg show <interface> allowed-ips`

### `[Peer] Endpoint = <peer's own address>:<port>`

- **Does:** where packets for that peer are sent first; WireGuard then follows the address the peer's packets
  actually come from
- **Why this value:** the peer's address on the machines' own network, as an IP address: `wg-quick` resolves a name
  only once, at start, and fails then if DNS is not up yet
- **When it is wrong:** a wrong address or port: no handshake until the peer itself sends first
- **Where it shows:** `wg show <interface> endpoints`

### `[Peer] PersistentKeepalive = 25` (a member's `keepalive`, only where needed)

- **Does:** sends an empty packet to that peer every 25 seconds when nothing else is sent
- **Why this value:** a member behind a firewall that lets it out and nothing in (stateful, like a router between
  a clients network and a services network) must keep its flow open itself: the firewall forgets a quiet UDP flow
  after its timeout (often 30 s or more), and the other side could not send first again. 25 s is WireGuard's
  usual value, below the common timeouts. Not set between members with nothing between them: no need for the
  traffic
- **When it is wrong:** missing where needed: the link works for a while after any traffic, then the side outside
  the firewall cannot reach the other (its pings go unanswered until the inner side sends)
- **Where it shows:** `wg show <interface> persistent-keepalive`

## Storage (role `hpc_storage` on the server, `hpc_mounts` on the clients)

The homes and the shared software on one NFSv4 server, reached over the mesh only. `sudo exportfs -v` on the
server and `findmnt -t nfs4` on a client show what is in force.

### `<path> <client>(rw,sync,no_subtree_check,root_squash)` (`/etc/exports.d/hpc-storage.exports`, `hpc_storage_exports`)

- **Does:** exports `<path>` to `<client>` (an address or a network), read-write; `sync` answers a write only once
  it is on the disk; `no_subtree_check` skips checking that a file handle is still inside the exported folder;
  `root_squash` makes a client's root `nobody` here
- **Why this value:** the client is the mesh's network only: a machine that is not a mesh member cannot reach the
  server's mesh address, and one on the machines' own network is not in the list. `sync` because a home lost on a
  server crash is worse than a slower write. `no_subtree_check` is the default and the advice of `exports(5)` (the
  check breaks a file renamed while open). `root_squash`, enforced by the role (it adds it and refuses
  `no_root_squash`): root on any client is root everywhere otherwise. NFS with `sec=sys` believes the uid a client
  sends; the network is the only fence, so it is kept to the mesh
- **When it is wrong:** a client not in the list: `mount.nfs4: access denied by server`. `no_root_squash`: any
  client's root can read and change every home. Ids that differ between a client and the server (users not from
  the same directory): files show another owner or a bare number, `Permission denied` on one's own home
- **Where it shows:** `sudo exportfs -v` on the server

### `vers3=n` (`/etc/nfs.conf.d/hpc-storage.conf`, `hpc_storage_nfs3`)

- **Does:** nfsd serves NFSv4 only (4.0, 4.1, 4.2)
- **Why this value:** v4 needs one TCP port (2049) and no mountd, statd or lockd for clients; v3 is only for old
  clients, and there are none. `nfs4` in the clients' lines asks for v4 anyway
- **When it is wrong:** an old client asking for v3: `requested NFS version or transport protocol is not
  supported`. Set and not restarted: v3 is still on (nfsd reads it at start only)
- **Where it shows:** `sudo cat /proc/fs/nfsd/versions` (`-3 +4 +4.1 +4.2`); `nfsconf --dump`

### `<disk> /srv/hpc ext4 defaults,nofail 0 2` (the server's `/etc/fstab`, `hpc_storage_device`) and `RequiresMountsFor=/srv/hpc` (nfsd's drop-in)

- **Does:** mounts the data disk at boot by its stable name; `nofail` lets the boot go on without it; the drop-in
  keeps nfsd from starting until the disk is mounted
- **Why this value:** a disk missing would otherwise stop the boot in emergency mode, with no SSH to see why. And
  with the boot going on, nfsd must not export the empty folder under the mount point: clients would write into
  the root disk and later see their files vanish when the disk comes back
- **When it is wrong:** without the drop-in and the disk missing: `ls /hpc/home` on a client shows an empty folder
  (or none of the homes) instead of failing
- **Where it shows:** `findmnt /srv/hpc`; `systemctl show nfs-server -p RequiresMountsFor`

### `x-systemd.automount,_netdev,nofail` (a client's `/etc/fstab`, `hpc_mounts`)

- **Does:** systemd makes an automount for the path: nothing is mounted at boot, the first look into the path
  mounts it. `_netdev`: a network file system (ordered after the network is up). `nofail`: a mount that fails holds
  up nothing
- **Why this value:** neither a boot nor a login (of a local user, whose home is not on the share) may wait for the
  server. The cluster's layer 1 (SSH, sudo, Ansible) works with the server off or the mesh down
- **When it is wrong:** a plain mount at boot with the server off: the boot waits the mount's whole timeout, then
  the unit has failed and nothing retries it
- **Where it shows:** `systemctl list-units --type=automount`; `findmnt <path>` (an `autofs` line, then `nfs4`)

### `x-systemd.mount-timeout=15` (`hpc_mounts_timeout`)

- **Does:** systemd stops a mount that has not finished in 15 seconds
- **Why this value:** `mount.nfs` otherwise retries for two minutes; a look into the path while the server is off
  would hang that long. 15 s is long enough for a server that is only slow (a mesh handshake, a busy disk)
- **When it is wrong:** too short over a slow link: mounts fail although the server answers
  (`journalctl -u hpc-home.mount`: `Mounting timed out`)
- **Where it shows:** `systemctl show hpc-home.mount -p TimeoutUSec`

### `x-systemd.after=wg-quick@<mesh>.service` (`hpc_mounts_after`)

- **Does:** orders the mount after the mesh's unit: at a boot it is mounted (at the first look) only once the mesh
  has been started, at a shutdown it is let go before the mesh goes down
- **Why this value:** the server is reached over the mesh only. Without it, a shutdown can take the mesh down first,
  then wait on a mount it can no longer reach. Only an order, not a dependency: the mesh going down does not take
  the mount with it (`Requires=` would), and a mount does not start the mesh
- **When it is wrong:** missing: a shutdown or reboot hangs up to 90 s on `Unmounting /hpc/home`
- **Where it shows:** `systemctl show hpc-home.mount -p After`

### Not set: `hard` (Linux's default), and the server's address, not its name

- `hard`: a read or write to a server that went away waits until it is back, then goes on. `soft` would return an
  error after `retrans` tries, and a program writing a file then has a hole in it. A shell that looks into
  `/hpc/home` while the server is off waits; `tech`'s home is not there, so `tech` is never caught
- The server by its mesh address: a name would ask DNS at each mount, and a mount must not depend on DNS
