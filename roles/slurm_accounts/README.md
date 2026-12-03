# Role `slurm_accounts`

Slurm's accounts and users in the accounting database, added with `sacctmgr` on the controller. An account or a
user association is added only when `sacctmgr -nP show assoc` does not have it; the role never changes or removes
one. Run it after `slurmctld` (the cluster must be registered).

## Variables

| Variable | Default | What |
|---|---|---|
| `slurm_accounts_accounts` | `[]` | `[{name, description, parent, fairshare}]`; parent `root` and fairshare `1` when left out; a parent before its children |
| `slurm_accounts_users` | `[]` | `[{name, account, fairshare}]`: a user's association with one account; fairshare `1` when left out |
| `slurm_accounts_organization` | `example` | the label `sacctmgr` asks every account to carry |

Every value: `docs/config.md` "Accounts".

## By hand

```
sudo sacctmgr -i add account research Description=research Organization=example Parent=root Fairshare=1
sudo sacctmgr -i add user scott Account=research Fairshare=1
sudo sacctmgr -nP show assoc format=account,user      # root||, research||, research|scott|
sshare -a                                             # the shares, as the scheduler sees them
```

Taking one out is `sudo sacctmgr -i delete user scott account=research`, never the role's job.
