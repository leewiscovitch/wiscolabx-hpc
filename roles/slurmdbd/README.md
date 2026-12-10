# Role `slurmdbd`

Slurm's accounting daemon with its database on the same machine (the controller): MariaDB bound to `127.0.0.1`
with InnoDB set as Slurm's accounting guide asks, the database and its user, `slurmdbd.conf`, a drop-in so that
`slurmdbd` counts as started only once it listens, then the package and the daemon. Depends on `slurm_common` (the
`slurm` user, `/etc/slurm`).

The order matters: the package's postinst starts `slurmdbd` at once, so the file and the database are there before
it. At its first start slurmdbd makes its tables itself; slurmctld adds the cluster at its own first start.

## Variables

| Variable | Default | What |
|---|---|---|
| `slurmdbd_db_password` | required, a secret | the database user's password: 16 or more of letters, digits, `. _ -` (it goes into SQL as is) |
| `slurmdbd_host` | the machine's short host name | `DbdHost` |
| `slurmdbd_storage_host` | `localhost` | `StorageHost` |
| `slurmdbd_db_name`, `slurmdbd_db_user` | `slurm_acct_db`, `slurm` | `StorageLoc`, `StorageUser`: the database and user the role makes |
| `slurmdbd_mariadb_bind` | `127.0.0.1` | MariaDB's `bind-address` |
| `slurmdbd_mariadb_buffer_pool` | `512M` | `innodb_buffer_pool_size` (Slurm asks for 4 GiB or more; a small controller cannot) |
| `slurmdbd_mariadb_lock_wait_timeout` | `900` | `innodb_lock_wait_timeout` |
| `slurmdbd_communication_parameters` | `[]` | `CommunicationParameters` in `slurmdbd.conf`; `NoInAddrAny` binds slurmdbd to its name's address, which must then be `slurm_common_accounting_host` (the role checks); empty: no line, all addresses |

Every value: `docs/config.md` "Accounting" and "The daemons' units".

## What it writes

- `/etc/mysql/mariadb.conf.d/60-slurmdbd.cnf`; the database and the user (SQL over MariaDB's socket as root; run
  only when logging in as the user with the password into the database fails)
- `/etc/slurm/slurmdbd.conf` (`slurm:slurm 0600`: the password is in it; never logged)
- `/etc/systemd/system/slurmdbd.service.d/ready.conf`

## By hand

```
sudo apt-get install -y mariadb-server mariadb-client
printf '[mysqld]\nbind-address = 127.0.0.1\ninnodb_buffer_pool_size = 512M\ninnodb_lock_wait_timeout = 900\n' \
  | sudo tee /etc/mysql/mariadb.conf.d/60-slurmdbd.cnf
sudo systemctl restart mariadb
sudo mariadb <<'SQL'
CREATE DATABASE IF NOT EXISTS slurm_acct_db;
CREATE USER IF NOT EXISTS 'slurm'@'localhost';
ALTER USER 'slurm'@'localhost' IDENTIFIED BY '<the password>';
GRANT ALL ON slurm_acct_db.* TO 'slurm'@'localhost';
SQL
# /etc/slurm/slurmdbd.conf (docs/config.md "Accounting"), then:
sudo chown slurm:slurm /etc/slurm/slurmdbd.conf && sudo chmod 0600 /etc/slurm/slurmdbd.conf
sudo mkdir -p /etc/systemd/system/slurmdbd.service.d
printf '[Service]\nExecStartPost=-/usr/bin/timeout 30 /bin/sh -c %s\n' \
  "'until ss -Hltn sport = :6819 | grep -q .; do sleep 0.5; done'" \
  | sudo tee /etc/systemd/system/slurmdbd.service.d/ready.conf
sudo apt-get install -y slurmdbd                           # starts it
sudo systemctl enable --now slurmdbd
sudo journalctl -u slurmdbd -b | tail                      # "slurmdbd version ... started"
sudo ss -ltnp | grep -E '6819|3306'                        # slurmdbd on every address, MariaDB on 127.0.0.1
```
