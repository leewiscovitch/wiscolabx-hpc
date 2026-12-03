# The config, every value explained

Each value the roles put into a Slurm file (`slurm.conf`, `cgroup.conf`, `slurmdbd.conf`, `gres.conf`) and into
the files around it (munge, the mesh, the NFS exports), one entry each. A value that is not here is not set: Slurm's
default stands, and `scontrol show config` shows it. A value nobody can explain is not set.

Grown with the roles: the mesh (`wg_mesh`) so far.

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
