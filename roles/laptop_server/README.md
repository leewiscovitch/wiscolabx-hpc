# Role `laptop_server`

A laptop as a server (a compute node): its lid can be shut and it never sleeps. A node asleep is a node Slurm
marks `DOWN`, its jobs lost, and nothing on the network wakes it.

## Variables

| Variable | Default | What |
|---|---|---|
| `laptop_server_lid` | `ignore` | logind's action for the lid, on battery, on mains and docked alike (`logind.conf(5)`) |
| `laptop_server_sleep` | `false` | `false`: the sleep targets masked; `true`: unmasked |
| `laptop_server_sleep_targets` | the five | `sleep`, `suspend`, `hibernate`, `hybrid-sleep`, `suspend-then-hibernate` `.target` |

None is required.

## By hand

```
sudo mkdir -p /etc/systemd/logind.conf.d
sudo tee /etc/systemd/logind.conf.d/50-laptop-server.conf <<'END'
[Login]
HandleLidSwitch=ignore
HandleLidSwitchExternalPower=ignore
HandleLidSwitchDocked=ignore
END
sudo systemctl kill --signal=HUP systemd-logind     # read again; a restart would end the login sessions
sudo systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target suspend-then-hibernate.target
```

Check: `systemd-analyze cat-config systemd/logind.conf | grep HandleLid` shows the three keys;
`systemctl is-enabled sleep.target` prints `masked`. Then the lid shut for a minute while SSH answers.
