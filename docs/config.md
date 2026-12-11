# The config, every value explained

Each value the roles put into a Slurm file (`slurm.conf`, `cgroup.conf`, `slurmdbd.conf`, `gres.conf`) and into
the files around it (munge, the mesh, the NFS exports), one entry each. A value that is not here is not set: Slurm's
default stands, and `scontrol show config` shows it. A value nobody can explain is not set.

Grown with the roles: the mesh (`wg_mesh`), storage (`hpc_storage`, `hpc_mounts`), MUNGE (`munge`), and the
Slurm (`slurm_common`, `slurmdbd`, `slurmctld`, `slurmd`, `slurm_client`) so far.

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
| `/etc/munge/munge.key` | `munge` | every machine that runs a Slurm daemon or command |
| `/etc/slurm/slurm.conf`, `cgroup.conf`, `gres.conf` | `slurm_common` | the same, the same bytes on all |
| `/etc/slurm/slurmdbd.conf`, `/etc/mysql/mariadb.conf.d/60-slurmdbd.cnf`, `slurmdbd.service.d/ready.conf` | `slurmdbd` | the controller |
| `slurmctld.service.d/after.conf` | `slurmctld` | the controller |
| accounts and users in the accounting database (not a file) | `slurm_accounts` | the controller |
| `slurmd.service.d/after.conf`, `/etc/default/grub.d/90-slurmd.cfg` (only with arguments) | `slurmd` | the compute nodes |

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

## MUNGE (`/etc/munge/munge.key`, role `munge`)

Slurm's daemons and commands prove who is asking with a MUNGE credential: `munged` on the sending machine seals the
uid, gid and time with the key, `munged` on the receiving machine opens it with the same key. `munge -n | unmunge`
tests one machine; `munge -n | ssh <other> unmunge` tests two.

### The key (`munge_key`), and the ids `munge` 450 (`munge_uid`, `munge_gid`)

- **Does:** the one secret every machine of the cluster shares. Written decoded (the bytes `mungekey` makes),
  `munge:munge 0400` in `/etc/munge` (0700)
- **Why this value:** 1024 random bytes, made once off the machines and kept with the lab's secrets, so a rebuilt
  machine gets the same key (the package would make a new one of its own: its postinst runs `mungekey -c` when there
  is no key, which is why the role writes the key **before** the package). The ids are fixed, made before the
  package, because the package takes the next free system id, which differs between machines
- **When it is wrong:** a machine with another key: `unmunge` there says `Invalid credential`, slurmctld logs
  `Invalid authentication credential` and the node stays `DOWN`. Clocks more than five minutes apart: `Expired
  credential` (time sync is on the machines' own network, layer 1). A key others can read: `munged` refuses to start
- **Where it shows:** `sudo md5sum /etc/munge/munge.key` on each machine (the same sum); `unmunge`'s `STATUS:`.
  `ENCODE_HOST` in `unmunge`'s output is the address the credential was sealed with as the receiving machine resolves
  it: on Ubuntu each machine names itself `127.0.1.1` in `/etc/hosts`, so the reader names itself there. Cosmetic

## Slurm (`/etc/slurm/slurm.conf`, role `slurm_common`)

The same bytes on every machine (the role checks it: each machine's checksum of the three files, compared by the
lab's playbook). `scontrol show config` shows what slurmctld has in force, every default included; `slurmctld`
reads the file at its start (a change: restart it, then `slurmd` on every node; the role's handler restarts the
daemons that run).

### `ClusterName=<name>` (`slurm_common_cluster`)

- **Does:** names the cluster; the accounting database keeps everything under this name
- **Why this value:** lower case (the database's tables are named after it). Set once: slurmctld keeps it in
  `StateSaveLocation/clustername` and refuses to start under another name
- **When it is wrong:** renamed later: `slurmctld` stops with `CLUSTER NAME MISMATCH` (remove the file by hand only
  if the old state is meant to go)
- **Where it shows:** `sacctmgr show cluster`; the first line of slurmctld's log, `started on cluster <name>`

### `SlurmctldHost=<name>(<mesh address>)` (`slurm_common_controller`)

- **Does:** where every daemon and command finds the controller: the name must be the controller's short host name
  (slurmctld starts only where it matches), the address in brackets is where the others connect
- **Why this value:** the mesh address, so the traffic stays on the mesh and no name has to resolve. One controller
  (no backup): the controller is a VM that moves to another host when its own fails
- **When it is wrong:** a name that is not the machine's: slurmctld exits, `This host (<x>) not a valid controller`.
  An address the others cannot reach: commands say `Unable to contact slurm controller (connect failure)`
- **Where it shows:** `scontrol ping`

### `SlurmUser=slurm`, the ids 64030 (`slurm_common_uid`, `slurm_common_gid`)

- **Does:** the user slurmctld and slurmdbd run as and own their files with (the default is `root`)
- **Why this value:** the package's units run them as `slurm` (`User=slurm`), and the daemon refuses a `SlurmUser`
  that differs from the user it runs as. 64030 is the id the package itself uses (its `sysusers.d` line `u! slurm
  64030`); the role makes the user first, the same on every machine
- **When it is wrong:** `root` here with the package's unit: the unit's user and `SlurmUser` disagree, which
  `slurmctld(8)` forbids (both must be the SlurmUser). Different ids on different machines: files on shared storage
  and in the state folder show the wrong owner
- **Where it shows:** `scontrol show config | grep SlurmUser`; `id slurm`

### `AuthType=auth/munge`

- **Does:** every message between Slurm's parts carries a MUNGE credential
- **Why this value:** the default, written so the dependency on `munged` is in plain sight. The other choice,
  `auth/slurm` (Slurm's own keys, since 23.11), is for a later step
- **When it is wrong:** `munged` down on a machine: its commands say `Authentication failure` / `Zero Bytes were
  transmitted or received`
- **Where it shows:** `scontrol show config | grep AuthType`

### `StateSaveLocation=/var/lib/slurm/slurmctld` (`slurm_common_state_dir`)

- **Does:** where slurmctld keeps the jobs, nodes and reservations it knows, across its restarts
- **Why this value:** the package's folder, on the controller's own disk (`slurm:slurm 0700`). Not on the shared
  storage: the controller must start with the file server off
- **When it is wrong:** not writable by `SlurmUser`: slurmctld exits at start. Lost: running jobs are forgotten
- **Where it shows:** `scontrol show config | grep StateSave`; `sudo ls /var/lib/slurm/slurmctld`

### `ReturnToService=2`

- **Does:** a node that is `DOWN` comes back to service by itself when its `slurmd` registers again with a valid
  configuration, whatever set it down. `DRAIN` (by hand, or for a fault in the node's line) is never lifted by it
- **Why this value:** the compute nodes are laptops that are switched off at times. With `1` only a node set down
  for not answering comes back; a machine that was off and boots again counts as rebooted, and stays `down` with
  `Reason=Node unexpectedly rebooted` (seen: a laptop powered off, then on by its clock's alarm, waited for
  `scontrol update nodename=<x> state=resume`). With `2` it comes back by itself. Taking a node out by hand is
  `state=drain`, which this leaves alone, so nothing is lost by `2`
- **When it is wrong:** `0` or `1`: nodes stay `down` after a boot as above (and with `0` also after a pause in the
  network). `2` with `state=down` used for maintenance: the node returns at its next registration (use `drain`)
- **Where it shows:** `scontrol show config | grep ReturnToService`; `sinfo -R` lists the reasons of nodes not in
  service

### `MailProg=/usr/bin/true`

- **Does:** the program slurmctld runs to mail a user about a job (`sbatch --mail-type`)
- **Why this value:** the machines have no mail program; the default `/bin/mail` does not exist, and slurmctld says
  `error: Configured MailProg is invalid` at every start. `true` does nothing and succeeds: a job asking for mail
  runs and nobody is mailed
- **When it is wrong:** left at the default: the error above at each start, harmless otherwise
- **Where it shows:** `scontrol show config | grep MailProg`

### `CommunicationParameters=NoCtldInAddrAny,NoInAddrAny` (`slurm_common_communication_parameters`; in `slurmdbd.conf`: `slurmdbd_communication_parameters`)

- **Does:** by default every daemon listens on all of its machine's addresses (`0.0.0.0`). `NoCtldInAddrAny` binds
  slurmctld, and `NoInAddrAny` slurmd and `srun`'s ports, to one address: **the one the machine's own name resolves
  to** (`gethostname()`, then the resolver, `/etc/hosts` first; Slurm's `slurm_setup_addr()`). The same word in
  `slurmdbd.conf` does it for slurmdbd: slurmdbd reads `CommunicationParameters` there, though its man page lists only
  the IPv6 and keep-alive options (read in Slurm 25.11's `src/slurmdbd/read_config.c`; seen on a cluster of one machine with Ubuntu's 25.11.2: `ss -ltnp` showed slurmctld, slurmd and slurmdbd each on the name's address only, MariaDB on `127.0.0.1`, also after a reboot)
- **Why this value:** none by default, as on the cluster this collection is written for: its machines have the mesh
  and their own address, and the firewall of the machines' network is the fence. A machine with a leg to a network it
  must not serve (a cluster of one on a board with a second way out) sets both, so that nothing of Slurm listens on
  that leg
- **When it is wrong:** the name resolves elsewhere (Ubuntu's `127.0.1.1 <name>` line in `/etc/hosts`): slurmd
  listens on `127.0.1.1:6818` where slurmctld never calls, and the node goes `DOWN` with `Not responding`; slurmdbd
  there and slurmctld cannot register. The roles refuse to go on when the name does not resolve to the machine's
  Slurm address (`slurm_common`'s `tasks/names.yml`, `slurmdbd`'s check against `slurm_common_accounting_host`).
  Not the address the controller is given in `SlurmctldHost=`: the name's, so both must agree
- **Where it shows:** `ss -ltnp | grep -E ':681[789]'` (one address each, not `0.0.0.0`); `getent ahostsv4 $(hostname)`;
  `scontrol show config | grep CommunicationParameters`

### `SlurmdParameters=allow_ecores` (`slurm_common_slurmd_parameters`)

- **Does:** on a chip with fast and slow cores (Intel's hybrid chips: P-cores, E-cores, LP E-cores), slurmd counts
  and hands out all of them. Without it slurmd narrows the machine to the P-cores on purpose: its log says
  `Reduced original range from <all> to <P-cores> to only include p-cores`, and `slurmd -C` prints only those
- **Why this value:** the compute nodes are laptops with such chips, where most cores are E-cores (a 12-core chip with
  two P-cores: without it, 2 cores of 12 for jobs). Slurm's reason for leaving them out is that a parallel job runs
  at the pace of its slowest core; on a cluster for learning, using the whole machine is worth more. With it, slurmd
  finds one CPU per core (`CPUs=<cores>`, `ThreadsPerCore=1`; the P-cores' second threads are left to the system)
  and checks the node line against that: no `config_overrides` needed (that one makes slurmd stop checking the
  hardware at all)
- **When it is wrong:** without it on such a chip, a line declaring the whole chip goes `INVAL` with `Low
  socket*core*thread count`, and stays drained after the fix until `scontrol update nodename=<x> state=resume`. A
  job's tasks land on cores of different speeds: timings vary with where a task ran
- **Where it shows:** `scontrol show config | grep SlurmdParameters`; the slurmd log at start (`CPUs=... Cores=...`);
  `srun -n<cores> grep Cpus_allowed_list /proc/self/status` (every core's first CPU once). `slurmd -C` does not
  read it: it still prints the P-cores only
- Not in the man page of every packaged version: it was found in the library (`strings libslurmfull.so | grep
  ecores`) and proven by a run

### `SchedulerParameters=<options>` (`slurm_common_scheduler_parameters`)

- **Does:** tunes the main scheduler and backfill (`bf_continue`, `defer`, `bf_window=`, `kill_invalid_depend`, ...)
- **Why this value:** none by default: Slurm's defaults suit a small queue, and an option is set only with its reason
  in the lab that sets it. One to know: **not** `kill_invalid_depend`, where a lab wants a job whose dependency can
  never be met to stay in the queue (`DependencyNeverSatisfied`) for a person to look at
- **When it is wrong:** an option misspelt is logged and ignored by slurmctld (`SchedulerParameters ... invalid`)
- **Where it shows:** `scontrol show config | grep SchedulerParameters`; `sdiag` (the backfill's cycles)

### `SchedulerType=sched/backfill`

- **Does:** besides starting jobs in priority order, starts a lower job early when it will end before the higher
  ones waiting could start anyway (it uses each job's time limit)
- **Why this value:** the default, and what nearly every cluster runs; it rewards honest `--time` limits, which is a
  thing to learn early
- **When it is wrong:** `sched/builtin`: strict order, small jobs wait behind a big one
- **Where it shows:** `scontrol show config | grep SchedulerType`; `sdiag` (the backfill's cycles)

### `SelectType=select/cons_tres`, `SelectTypeParameters=CR_Core_Memory`

- **Does:** hands out single cores and memory (and GPUs) of a node, so several jobs share a node; the default would
  give whole nodes
- **Why this value:** the nodes are few and small, whole-node jobs would leave them mostly idle; cores and memory
  together, so a job that asks for little CPU but much memory cannot crowd a node
- **When it is wrong:** without `_Memory`: memory is not counted, jobs on one node can ask for more than it has. With
  it, a node line without `RealMemory=` has 1 MB to give and every job is refused (`Requested node configuration is
  not available`)
- **Where it shows:** `scontrol show config | grep Select`; `scontrol show node` (`CfgTRES`, `AllocTRES`)

### `DefMemPerCPU=1000` (`slurm_common_def_mem_per_cpu`)

- **Does:** the memory (MB) a job gets for each of its CPUs when it asks none (`--mem`, `--mem-per-cpu`)
- **Why this value:** without it a job that asks no memory gets all of the node's memory, and with `CR_Core_Memory`
  one 1-core job then fills a node (seen: a second 1-CPU job waited with `(Resources)` beside 11 idle cores). The
  lab's value: a little under the nodes' memory over their CPUs (14000 MB over 12 CPUs: 1166), round
- **When it is wrong:** too high: fewer jobs fit than cores; too low: jobs that ask nothing die with `Out Of Memory`
- **Where it shows:** `scontrol show config | grep DefMemPerCPU`; `squeue -o "%i %C %m"` (the memory each job got)

### `PriorityType=priority/multifactor`

- **Does:** a job's priority from weighted factors (age, fair share, size, partition, QOS) instead of its arrival
- **Why this value:** fair share between the accounts is part of what is learned here. Until weights are set
  (`PriorityWeight*`: only the fair-share one is set, below) every job has the same priority and the order is the arrival's
- **When it is wrong:** `priority/basic`: arrival order only, `sshare` shows nothing
- **Where it shows:** `scontrol show config | grep Priority`; `sprio`, `sshare`

### `PriorityWeightFairshare=10000` (`slurm_common_priority_weight_fairshare`), `PriorityCalcPeriod=1` (`slurm_common_priority_calc_period`)

- **Does:** the first is the weight of the fair-share factor (0 to 1, how far an account is under its share) in a
  job's priority; the second, in minutes, how often the usage behind it is recalculated
- **Why this value:** without a weight every factor is 0 and fair share changes nothing. Fair share is the only
  factor weighted (age, size and the rest stay 0), so the order of waiting jobs is its alone and `sprio` shows
  one clear number. 10000 leaves room under it for others later. The period is Slurm's 5 minutes cut to 1 so a
  test sees the usage move within the minute
- **When it is wrong:** a weight of 0: `sprio` shows 0 for everyone, the order is the arrival's; a period of 1
  on a cluster of thousands of jobs is a load on slurmctld (a lab of three laptops never feels it)
- **Where it shows:** `scontrol show config | grep Priority`; `sprio -l`; `sshare -a`
- **Seen** (a 12-CPU node; five 4-CPU jobs of `scott`'s in `research`, three running; 90 s later one more of
  `scott`'s and one of `knives`' in `teaching`, which had used nothing):

  ```
  JOBID PARTITION   USER  ACCOUNT PRIORITY ... FAIRSHARE ...
     24 compute    scott research     2500       2500
     25 compute    scott research     2500       2500
     26 compute    scott research     2500       2500     <- scott's late job
     27 compute   knives teaching    10000      10000     <- knives' goes first
  Account       User  RawShares NormShares RawUsage EffectvUsage FairShare
   research            1         0.333      1052     0.618919
    research  scott    1         0.500      1052     1.000000     0.250000
    research  stephen  1         0.500         0     0.000000     0.500000
   teaching            1         0.333         0     0.000000
    teaching  knives   1         1.000         0     0.000000     1.000000
  ```

  `FairShare` 0.25 times the weight 10000 is 2500: `scott` used all of `research`'s usage. Two jobs in the same
  account get the same number; the order among them is by job id

### `EnforcePartLimits=ALL` (`slurm_common_enforce_part_limits`)

- **Does:** whether `sbatch`/`srun` refuse a job that asks more than a partition allows (`MaxTime`, here); `ALL`:
  refused if it breaks the limit of any partition it asked for
- **Why this value:** Slurm's default `NO` accepts the job and leaves it `PENDING` with the reason
  `PartitionTimeLimit` for ever (seen: `sbatch -p debug -t 45`, with `debug` at 30 minutes). A refusal at once, with
  the reason, is what a user can act on
- **When it is wrong:** `NO`: jobs that can never run sit in the queue; `ANY` with several partitions: a job is
  accepted if one fits, and a user may not know which
- **Where it shows:** `sbatch: error: Batch job submission failed: Requested time limit is invalid (missing or
  exceeds some limit)`; `scontrol show config | grep EnforcePartLimits`

### `ProctrackType=proctrack/cgroup`

- **Does:** keeps track of a job's processes by its cgroup, so none escapes (a daemon a job starts is still the
  job's, and is killed with it)
- **Why this value:** the only way that cannot be dodged, and needed by the cgroup limits below. The package carries
  the cgroup plugins in `slurm-wlm-basic-plugins`
- **When it is wrong:** `proctrack/linuxproc`: a process that re-parents itself is lost and outlives the job
- **Where it shows:** `scontrol show config | grep Proctrack`; `systemd-cgls` on a node shows `slurmstepd` scopes

### `TaskPlugin=task/cgroup,task/affinity`

- **Does:** `task/cgroup` holds each job to its cores, memory and devices (`cgroup.conf`); `task/affinity` pins each
  task to its cores
- **Why this value:** both, as Slurm's docs advise: the cgroup is the fence, affinity is the placement within it
- **When it is wrong:** without `task/cgroup`: `cgroup.conf`'s limits do nothing, a job uses every core
- **Where it shows:** `scontrol show config | grep TaskPlugin`; in a job, `grep Cpus_allowed_list /proc/self/status`

### `JobAcctGatherType=jobacct_gather/cgroup`

- **Does:** reads each job's CPU and memory use from its cgroup, for `sstat` while it runs and `sacct` after
- **Why this value:** the same source as the limits; `jobacct_gather/linux` reads `/proc` instead
- **When it is wrong:** `jobacct_gather/none`: `sacct` has no `MaxRSS`, `TotalCPU`
- **Where it shows:** `scontrol show config | grep JobAcctGather`; `sacct -j <job> -o JobID,MaxRSS,TotalCPU`

### `AccountingStorageType=accounting_storage/slurmdbd`, `AccountingStorageHost=<controller's mesh address>` (`slurm_common_accounting_host`)

- **Does:** slurmctld sends every job's record to slurmdbd, which keeps them in the database; the commands
  (`sacct`, `sacctmgr`, `sreport`) ask slurmdbd at this address too, from whatever machine they run on
- **Why this value:** slurmdbd beside slurmctld on the controller, reached by the mesh address (never `localhost`:
  the login node reads the same line; the role refuses it). Not on a cluster of one machine either: slurmdbd listens
  on all addresses or, with `NoInAddrAny`, on its name's address, never on `localhost` alone; the controller's
  address is the one that always reaches it
- **When it is wrong:** slurmdbd down: slurmctld keeps working and queues the records (`sdiag`: `DBD Agent queue
  size`), sends them when it is back; commands say `Unable to connect to database`
- **Where it shows:** `sacctmgr show cluster` (`ControlHost` and `ControlPort` filled once slurmctld is registered;
  empty and `0`: see the unit's `ready.conf` below)

### `AccountingStorageEnforce=associations,limits,qos`

- **Does:** a job runs only for a user who has an association (user, account, cluster) in the database, within its
  limits and QOS
- **Why this value:** the accounts are how this cluster decides who may run and who gets what share: a user the
  directory knows but no account names must be refused, with a message that says why
- **When it is wrong:** without it, anybody who can log in runs anything. With it and no associations yet (before
  the accounts are made): every job is refused, `Invalid account or account/partition combination specified`
- **Where it shows:** `scontrol show config | grep Enforce`; `sacctmgr show assoc`

### `AccountingStoreFlags=<flags>` (`slurm_common_accounting_store_flags`)

- **Does:** what the accounting database keeps of a job beyond its numbers: `job_comment` (the job's `--comment`, or
  one set later by `scontrol update`), `job_env` (its environment at submit), `job_script` (its batch script),
  `job_extra` (its `--extra`)
- **Why this value:** none by default: the database keeps only what a lab reads back. A lab that writes who
  approved a job into its comment sets `job_comment`, so the words stay in `sacct` after the job has left the queue
  (without it, `sacct -o Comment` is empty). `job_env` and `job_script` can hold secrets and grow the database
- **When it is wrong:** a flag misspelt stops slurmctld at its start (`AccountingStoreFlags invalid`); only jobs
  that end after the change are kept with the flag. slurmctld must be restarted (and slurmdbd, which reads the same
  file, so that both agree)
- **Where it shows:** `scontrol show config | grep AccountingStoreFlags`; `sacct -X -j <id> -o JobID,Comment%60`

### `Licenses=<name>:<count>,...` (`slurm_common_licenses`)

- **Does:** counted resources of the whole cluster, not of a node: a job asks them (`sbatch -L name:n`), Slurm hands
  them out like cores and a job that finds them taken waits with the reason `Licenses`. Slurm only counts: a job that
  asked none can still use the thing they stand for
- **Why this value:** none by default. A cluster that runs work with a limit outside the machines (a tool's seats, a
  service that allows N at once, one writer to a repository) names the limit here, so the queue says why a job waits
  instead of the job finding out when it runs
- **When it is wrong:** a count too high: jobs run together that should not; a job asking a name not on the line is
  refused at submission (`Invalid license specification`). A changed count takes effect at `scontrol reconfigure`
- **Where it shows:** `scontrol show lic` (total, used, free per name); `squeue -o '%i %W %r'`

### `GresTypes=gpu` (from the nodes' `gres`)

- **Does:** names the kinds of generic resources the nodes may have; a `Gres=` of another kind is refused
- **Why this value:** written from the kinds the nodes' lists name, so it cannot disagree with them
- **When it is wrong:** a kind missing here: slurmctld refuses the node lines that name it
- **Where it shows:** `scontrol show config | grep GresTypes`

### `NodeName=<name> NodeAddr=<mesh address> <line> Gres=<name>:<type>:<count>` (`slurm_common_nodes`)

- **Does:** a compute node: its name (its short host name), where slurmctld reaches it, what it has
- **Why this value:** `NodeAddr` the mesh address, so Slurm never asks DNS and its traffic stays on the mesh. The
  line (`CPUs`, the sockets, cores and threads, `RealMemory` in MB) is decided per machine from what `slurmd -C`
  prints, and is the lab's to set; `RealMemory` a little under what the machine has, so the system keeps some.
  `Gres` counts each node's `gres` entries by name and type
- **When it is wrong:** more than the machine has: the node goes `INVAL` / `DRAIN` with `Low socket*core*thread
  count` or `Low RealMemory`, and stays drained once fixed until `scontrol update nodename=<x> state=resume`. A
  wrong `NodeAddr`: the node stays `DOWN`, `Not responding`. A hybrid chip: see `SlurmdParameters` above
- **Where it shows:** `scontrol show node <name>`; `sinfo -N -l`. Before its `slurmd` runs a node is `unk`

### `PartitionName=<name> Nodes=<list> [Default=YES] MaxTime=<time> [PriorityTier=<n>]` (`slurm_common_partitions`)

- **Does:** a queue: which nodes, the longest a job may ask for, which partition a job lands in when it names none
  (`Default=YES`, exactly one), and which partition's jobs the scheduler looks at first (`PriorityTier`, higher first)
- **Why this value:** the lab's: here `compute` (the default, a day) and `debug` (the same nodes, half an hour, tier
  2: short tests start before long work). The role refuses a partition naming a node that is not in the node list,
  and anything but exactly one default
- **When it is wrong:** a job asking for more than `MaxTime`: it waits with `PartitionTimeLimit` (pending forever)
- **Where it shows:** `scontrol show partition`; `sinfo`

### Not set

- `SlurmctldPidFile`: started by systemd with `--systemd`, slurmctld writes no PID file (seen: its folder stays
  empty); systemd has the PID from the daemon itself
- `SlurmctldLogFile`, `SlurmdLogFile`: unset, the daemons log to syslog, which is the journal: `journalctl -u
  slurmctld`
- `SlurmctldPort`, `SlurmdPort`, `DbdPort`: the defaults 6817, 6818, 6819
- An address to listen on: by default slurmctld, slurmd and slurmdbd listen on every address of the machine; the
  others reach them only by the mesh address they are given. `CommunicationParameters` above binds each to one

## cgroup.conf (`/etc/slurm/cgroup.conf`, role `slurm_common`)

Read by `slurmd` on each node when a job starts. What is in force for a job: `cat
/sys/fs/cgroup/system.slice/slurmstepd.scope/job_<id>/cpuset.cpus.effective` (and `memory.max`) on its node.

### `CgroupPlugin=cgroup/v2`

- **Does:** the kernel's cgroup v2 (the one tree), which Ubuntu runs alone
- **Why this value:** written rather than left to `autodetect`, so a machine on v1 fails loudly instead of acting
  differently
- **When it is wrong:** on a v1 machine: `slurmd` fails at start
- **Where it shows:** `scontrol show config` lists it under the cgroup part; `stat -fc %T /sys/fs/cgroup` says `cgroup2fs`

### `ConstrainCores=yes`, `ConstrainRAMSpace=yes`, `ConstrainSwapSpace=yes`, `ConstrainDevices=yes`

- **Does:** a job may use only its cores (`cpuset`), only the memory it asked for (`memory.max`; above it, the
  kernel's OOM killer ends the job), no more swap than that, and only the devices it was given (a GPU it did not ask
  for is not there)
- **Why this value:** the fences are the point of a shared node: one user's job cannot slow, starve or crash
  another's. Swap held too, else a job over its memory slows the whole node by swapping instead of ending
- **When it is wrong:** off: a job asking for one core uses all; the node's memory runs out and the wrong process is
  killed
- **Where it shows:** in a job, `nproc` and `cat /proc/self/cgroup`; `sacct -o State` says `OUT_OF_MEMORY` for a
  job ended at its limit

## gres.conf (`/etc/slurm/gres.conf`, role `slurm_common`)

### `NodeName=<name> Name=gpu Type=<type> File=<device>` (each node's `gres`)

- **Does:** which device file is the node's GPU: `slurmd` gives a job that asked for it (`--gres=gpu:1`) that file,
  and `ConstrainDevices` hides it from every other job
- **Why this value:** written for each node by its name, so one file serves every machine (each `slurmd` takes its
  own lines). The device is the render node (`/dev/dri/renderD<n>`), what compute programs open
- **When it is wrong:** a file that does not exist: the node goes `INVAL` (`gres/gpu count reported lower than
  configured`)
- **Where it shows:** `scontrol show node <name>` (`Gres=`); `slurmd -G` on the node

## Accounting (`/etc/slurm/slurmdbd.conf` and MariaDB, role `slurmdbd`)

`slurmdbd` keeps the cluster's records in MariaDB on the same machine. `slurmdbd.conf` holds the database password:
`slurm:slurm 0600` (slurmdbd refuses to start on a file others can read). slurmdbd logs to the journal:
`journalctl -u slurmdbd`.

### `DbdHost=<controller's short host name>` (`slurmdbd_host`)

- **Does:** the machine slurmdbd runs on; it checks this against its own host name
- **Why this value:** the controller's name (Ubuntu's `hostname -s`)
- **When it is wrong:** slurmdbd exits: `This host not configured to run SlurmDBD`
- **Where it shows:** `journalctl -u slurmdbd` at start

### `SlurmUser=slurm`, `PidFile=/run/slurmdbd/slurmdbd.pid`

- **Does:** the user slurmdbd runs as (the unit's `User=` must match), where it writes its PID
- **Why this value:** the unit runs it as `slurm` and makes `/run/slurmdbd` for it (`RuntimeDirectory=`); the default
  PID file `/var/run/slurmdbd.pid` is not writable by `slurm` (unlike slurmctld, slurmdbd under `-D` does write one)
- **When it is wrong:** the default PID file: an error at each start
- **Where it shows:** `ls /run/slurmdbd/`

### `StorageType=accounting_storage/mysql`, `StorageHost=localhost`, `StorageLoc=slurm_acct_db`, `StorageUser=slurm`, `StoragePass=<password>` (`slurmdbd_storage_host`, `slurmdbd_db_name`, `slurmdbd_db_user`, `slurmdbd_db_password`)

- **Does:** where the records go: MariaDB (the MySQL plugin, package `slurm-wlm-mysql-plugin`), on this machine, the
  database `slurm_acct_db` as user `slurm` with its password
- **Why this value:** the database is slurmdbd's alone and beside it, reached by MariaDB's local socket port. The
  names are Slurm's defaults, written because the role makes these very objects (`CREATE DATABASE`, `CREATE USER
  ... IDENTIFIED BY`, `GRANT ALL ON slurm_acct_db.*`): the file and the SQL name the same things. slurmdbd makes its
  tables itself at its first start
- **When it is wrong:** a wrong password: slurmdbd exits, `mysql_real_connect failed: 1045 Access denied`
- **Where it shows:** `sudo mariadb -e 'SHOW TABLES' slurm_acct_db` (`<cluster>_job_table` and the like, named
  after the cluster)

### `bind-address = 127.0.0.1` (`/etc/mysql/mariadb.conf.d/60-slurmdbd.cnf`, `slurmdbd_mariadb_bind`)

- **Does:** MariaDB listens on this machine only
- **Why this value:** only slurmdbd talks to it. Ubuntu's own `50-server.cnf` says the same; written here so the
  choice does not depend on it
- **When it is wrong:** another address: the database is open to every machine that reaches it
- **Where it shows:** `sudo ss -ltnp | grep 3306`

### `innodb_buffer_pool_size = 512M`, `innodb_lock_wait_timeout = 900` (`slurmdbd_mariadb_buffer_pool`, `slurmdbd_mariadb_lock_wait_timeout`)

- **Does:** InnoDB's cache of tables and indexes in memory; how long a query waits for a lock before it gives up
- **Why this value:** Slurm's accounting guide asks for a pool of 5 to 50 percent of the memory and at least 4 GiB,
  and a lock wait of 900 s (purges and big reports hold locks long; MariaDB's 50 s would fail them). The controller
  here has 3 GiB in all, shared with slurmctld: 512M is a sixth, and slurmdbd says so at each start, `error: Database
  settings not recommended values: innodb_buffer_pool_size`: expected, and harmless at this size of database
- **When it is wrong:** too large for the machine: MariaDB or slurmctld is killed for memory. The lock wait too
  short: `sacctmgr` and purges fail with `Lock wait timeout exceeded`
- **Where it shows:** `sudo mariadb -e "SHOW VARIABLES LIKE 'innodb_%'"`; the line above in `journalctl -u slurmdbd`

## Accounts (the accounting database, role `slurm_accounts`)

`AccountingStorageEnforce=associations,limits,qos` makes every job belong to an account the database knows: a
user's *association* with an account. `sacctmgr` writes them; the role adds what is missing and never removes.

### An account under `root` (`slurm_accounts_accounts`: `name`, `description`, `parent`, `fairshare`)

- **Does:** a group users belong to, and the unit fair share is shared out between. Accounts form a tree under
  `root`; a child's usage counts for its parent
- **Why this value:** two accounts under `root` with equal shares (`fairshare` 1 each): `research` and `teaching`,
  so what one uses lowers its users' priority against the other's. Equal, because there is no reason yet to
  favour one
- **When it is wrong:** a job from a user with no association is refused (`Invalid account or account/partition
  combination specified`); a parent that does not exist makes `sacctmgr add account` fail
- **Where it shows:** `sacctmgr -nP show assoc format=account,user,share`; `sshare -a`

### A user in an account (`slurm_accounts_users`: `name`, `account`, `fairshare`)

- **Does:** the association that lets that user submit under that account; the user's `fairshare` is their
  share inside the account
- **Why this value:** every user of the group that may log in gets one, equal shares inside the account. The names
  are the short names the directory's users have on the machines (`getent passwd`)
- **When it is wrong:** a name the machine does not know is still added (sacctmgr does not ask the system); a user
  in the directory but with no line here can log in and not submit
- **Where it shows:** `sacctmgr -nP show assoc`; `sshare -a`; `sacct -u <name>`

## The daemons' units (drop-ins, roles `slurmdbd`, `slurmctld`, `slurmd`)

### `ExecStartPost=-/usr/bin/timeout 30 /bin/sh -c 'until ss -Hltn sport = :6819 | grep -q .; do sleep 0.5; done'` (`slurmdbd.service.d/ready.conf`)

- **Does:** slurmdbd counts as started only once it listens on 6819 (30 s at most; the `-` means a timeout never
  fails slurmdbd itself)
- **Why this value:** the package's unit is `Type=simple`: systemd calls it started the moment it runs, before it
  listens. A slurmctld ordered after it then starts first in effect, its registration with slurmdbd is refused
  (`Connection refused`, `Association database appears down, reading from state files`), and slurmctld tries again
  only about five minutes later: until then `sacctmgr show cluster` shows `ControlHost` empty and `ControlPort` 0
  (seen after a reboot: registered 5 min 1 s after the start). systemd treats a `Type=simple` unit as started only
  once its `ExecStartPost` is done
- **When it is wrong:** without it, after every boot: five minutes with the controller unregistered as above (or
  `systemctl restart slurmctld` sooner)
- **Where it shows:** `systemctl show slurmdbd -p ExecStartPost`; after a boot, `sacctmgr show cluster` with a port

### `After=`, `Wants=` (`slurmctld.service.d/after.conf`, `slurmctld_after`)

- **Does:** slurmctld starts after these units, and pulls them in
- **Why this value:** the lab names the mesh's unit (`wg-quick@<interface>`: its address must be up for the others to
  reach the controller there) and `slurmdbd.service` where slurmdbd is beside it (with `ready.conf` above, slurmctld
  then finds it listening). The package's unit already orders it after `munge` and the network
- **When it is wrong:** without the mesh: slurmctld starts before its address is there; it listens on every address,
  so it is reachable once the mesh comes up, but its first contacts fail
- **Where it shows:** `systemctl show slurmctld -p After -p Wants`

### `After=`, `Wants=`, `Restart=on-failure`, `RestartSec=10` (`slurmd.service.d/after.conf`, `slurmd_after`, `slurmd_restart_sec`)

- **Does:** slurmd starts after these units and pulls them in; if it exits with an error, systemd starts it again
  10 s later (the package's unit never restarts it)
- **Why this value:** the lab names the mesh's unit (slurmctld reaches the node at its mesh address), `munge` (already
  in the package's `After`, named for clarity) and the shares' automount units (a job's working folder may be on
  them; an automount costs nothing until used). The restart: a slurmd that dies at a boot (no mesh yet, a fault)
  tries again instead of leaving the node `DOWN` for good. 10 s is short enough for a laptop that just booted and
  long enough to stay under systemd's start limit (5 starts in 10 s)
- **When it is wrong:** without the mesh: slurmd starts before its address exists, its registration fails until the
  next try; without the restart, a slurmd that failed once stays dead and the node `down*`
- **Where it shows:** `systemctl show slurmd -p After -p Wants -p Restart -p RestartUSec`

## The kernel's arguments (`/etc/default/grub.d/90-slurmd.cfg`, role `slurmd`)

### `GRUB_CMDLINE_LINUX_DEFAULT="$GRUB_CMDLINE_LINUX_DEFAULT <args>"` (`slurmd_kernel_args`, `slurmd_kernel_reboot`)

- **Does:** adds arguments to the kernel's command line at the next boot (GRUB only); `slurmd_kernel_reboot` lets
  the role reboot a machine whose running kernel lacks one of them
- **Why this value:** none by default. The case it was made for, `nosmt` (one thread per core, so `ThreadsPerCore=1`
  matches the hardware), turned out not needed on a hybrid chip: with `allow_ecores` slurmd counts one CPU per core
  by itself. Kept for a chip where it is
- **When it is wrong:** an argument the kernel does not know is ignored with a line in `dmesg`; a reboot without
  `slurmd_kernel_reboot` never happens by itself: the role prints that one is needed
- **Where it shows:** `cat /proc/cmdline`; `cat /etc/default/grub.d/90-slurmd.cfg`
