# Working on Mila: the mila-dev setup

Agents run on one long-lived compute node, `mila-dev`, so they keep going when
a laptop sleeps or you switch from the work laptop to the home one. Herdr shows
them; VS Code opens on the same node when you want to look at outputs.

```
 laptop (work or home)
   │
   │  ssh mila            login node, 2FA, one shared connection
   ▼
 login.server.mila.quebec
   │
   │  ssh mila-dev        jumps on to the node the job is running on
   ▼
 compute node (cn-xxxx), job "mila-dev"
   ├── herdr-core         keeps your terminals and agents alive
   └── VS Code server     only while a VS Code window is open
```

## The names, by kind

"mila-dev" is three things that share a name on purpose. Most of the confusion
comes from that, so here they are by kind.

| Name | Kind | Where it lives | What it is |
|---|---|---|---|
| `mila-dev` | **Slurm job** | Mila's queue (`squeue --me`) | The allocation that holds the node: 4 CPUs, 16 GB, `main-cpu`, until its time limit. It runs `sleep`; it exists only to keep the node yours. |
| `ssh mila-dev` | **ssh host** | `home/.ssh/config` + `home/.local/bin/mila-dev-proxy` | A shortcut for "the node that job is on". The proxy asks Slurm which node it is, then connects through the login node. |
| `mila-dev` in Herdr | **Herdr machine** | registered with `hc machine add mila-dev` | Herdr's name for that node. It reaches it with `ssh mila-dev`. |
| `mila-login` | **laptop command** | `home/.config/zsh/laptop.zsh` | Makes sure the shared connection to the login node works; logs in again (2FA) if it's dead. |
| `mila-job` | **laptop command** | `laptop.zsh` | Makes sure the `mila-dev` job is running: submits it if not, waits until it starts. Runs `mila-login` first. |
| `mila code <path>` | **laptop command** | `laptop.zsh` (wraps milatools' `mila code`) | VS Code on the `mila-dev` node: runs `mila-job`, then opens VS Code on that job. Add `--alloc …` for a separate one-off job instead (a GPU). |
| `mila-herdr` | **laptop command** | `laptop.zsh` | The daily one: `mila-job`, reconnect Herdr to the node, show your Mila space. |
| `mila-herdr --gpu` | **laptop command** | `laptop.zsh` | The same for a GPU node: job, ssh host and Herdr machine all called `mila-gpu`. See [A GPU node](#a-gpu-node-mila-gpu). |
| `code [path]` | **node command** | `home/.config/zsh/mila.zsh` | Typed on the node in a Herdr terminal: prints a link that opens that folder in VS Code on your laptop. |
| `mila-code` | **milatools' job name** | Mila's queue | What milatools calls the one-off jobs `mila code --alloc …` starts. You never type it; it's why the dev job is called `mila-dev` instead, so the two are never mixed up. |

Rule of thumb: commands with a **hyphen** (`mila-login`, `mila-job`,
`mila-herdr`) are yours, in `laptop.zsh`. **`mila` followed by a word**
(`mila code`) is milatools. **`ssh …`** connects somewhere. **`hc …`** talks to
Herdr's core.

## Once per laptop

1. Clone the dotfiles and run `./bootstrap.sh` (brings `laptop.zsh`, the ssh
   config and the proxy script).
2. Make sure `ssh mila true` works (your key is on Mila; approve the 2FA).
3. Install Herdr, then `hc machine add mila-dev`. This registers the node with
   Herdr and installs herdr-core in your Mila home folder the first time. The
   job must be running (`mila-job`) when you do it.

## Every day

```sh
mila-herdr          # in any Herdr terminal on the laptop
```

That logs in if needed, starts the job if needed (and waits in the queue),
reconnects Herdr and opens your Mila space. Your agents from yesterday are
still there, unless the job reached its time limit (below).

To look at something an agent made:

- `code .` in that agent's terminal on the node, then click the link, or
- `mila code ~/projects/sham` from a laptop terminal.

Switching laptops: close one, open the other, run `mila-herdr`. Same spaces,
same agents.

## When the job ends

Every Slurm job has a time limit. When it's reached, everything on the node
stops. Next `mila-herdr` submits a new job. In each project, `claude --continue`
picks the conversation up again: Claude Code keeps its history in `~/.claude`
in your Mila home, which every node sees.

To end the job yourself: `ssh mila 'scancel --me --name=mila-dev'`.

## A GPU node: mila-gpu

```sh
mila-herdr --gpu    # in any Herdr terminal on the laptop
```

Like `mila-herdr`, for a second job, `mila-gpu`, with a GPU
(`MILA_GPU_FLAGS` in `laptop.zsh`: 1 GPU, 4 CPUs, 32 GB, `main`). Its node is
`ssh mila-gpu` and a Herdr machine of the same name, which the first run adds.
It's for agents that work on a GPU for hours; `mila-dev` stays the everyday node.

- **It ends at night**: at the next 1am, but at least 6 hours after you ask.
  Started at noon it ends at 1am; at 8pm, 2am; at midnight, 6am. Started
  between 1am and 7am it runs to 1am the next night. A new job asks for that
  much time; once it starts, its limit is shortened so the queue wait doesn't
  push the end later. Running it again while the job runs changes nothing.
- **Its own Herdr core session** (`gpu`): Herdr's core keeps its state in
  `~/.local/state/herdr-core/<session>/` in the home folder every node shares,
  so a second node on the default session would collide with `mila-dev`'s.
- When it ends its agents stop, as on `mila-dev`; `claude --continue` picks
  the conversation up again. End it early:
  `ssh mila 'scancel --me --name=mila-gpu'`.

## When something fails

| Symptom | Likely cause | Fix |
|---|---|---|
| Commands hang, then fail, after the laptop slept | The shared ssh connection is dead | `mila-login` (any of the commands above runs it) |
| `No running mila-dev job` | The job ended or was never started | `mila-job` |
| `Waiting for the mila-dev job to start…` for a long time | The queue is busy | Wait, or lower the resources in `MILA_DEV_FLAGS` in `laptop.zsh` |
| `ssh mila`: `Network is unreachable` | Mila's network, not your laptop | Check Mila's status channel |
