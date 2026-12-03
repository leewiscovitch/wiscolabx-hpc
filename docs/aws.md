# The map to AWS

Each piece of this cluster, and what it is in AWS ParallelCluster (and AWS PCS, Parallel Computing Service), so
that building the same in AWS starts from a map. Grown as the pieces are built: a role's row says which role.

| Here | In AWS ParallelCluster (and PCS) |
|---|---|
| the controller (`slurmctld`) | the head node (PCS: the controller AWS runs, out of sight) |
| the login machine | a login node |
| the compute nodes, always there | static compute nodes |
| (later: nodes made when jobs wait) | dynamic nodes, the default there |
| the file server (NFS: homes, `/opt/apps`) | EFS or FSx for Lustre, mounted on every node |
| `slurmdbd` with MariaDB | accounting with an RDS database |
| the directory through SSSD | a directory service (AWS Managed Microsoft AD), the same SSSD |
| the distribution on the disk plus Ansible | the machine image (AMI) and its build |
| the mesh | the VPC's subnet and its security groups |
| the lab's tofu and playbooks | the cluster's one config file and `pcluster` (PCS: its API and launch templates) |

## What differs, and matters

- **The network.** Here the mesh is WireGuard over a network the cluster does not own, with a smaller packet
  size and encryption on every packet; in AWS the nodes share a subnet and the security groups say who may reach
  whom. The mesh's cost on MPI is measured here; in AWS the same question is the placement group and the network
  adapter (EFA)
- **Nodes on demand.** AWS's default is compute that exists only while jobs need it (Slurm's power saving
  starting and stopping instances). Here the nodes are machines that are on or off; a node that is off is
  `DOWN`. The concepts (`ResumeProgram`, `SuspendTime`, `CLOUD` nodes) are a later step
- **The config's owner.** ParallelCluster writes `slurm.conf` itself from its config file, and PCS hides most of
  it. Knowing each value (`docs/config.md`) is what lets one read what they wrote
