# Verify the gcr SSH agent switch on Arch

Instructions for an agent that runs on the personal Arch Linux machine.
Do the checks, fix what is needed, then report. Do not merge or push to `develop` without approval from the user.

## Context

The work machine (Pop!_OS, KDE Plasma) moved from a custom `ssh-agent.service` unit to the gcr SSH agent (`$XDG_RUNTIME_DIR/gcr/ssh`).
This branch (`wip/gcr-ssh-agent`) has these changes:

| Change | Effect |
|---|---|
| Delete `dotfiles/.config/systemd/user/ssh-agent.service` | The custom agent unit is no longer stowed into `~/.config/systemd/user/` |
| Add `dotfiles/.config/plasma-workspace/env/ssh-agent.sh` | Plasma sessions export `SSH_AUTH_SOCK=$XDG_RUNTIME_DIR/gcr/ssh` and unset `SSH_ASKPASS` |
| Add `dotfiles/.config/python_keyring/keyringrc.cfg` | Python `keyring` always uses the SecretService backend |

The work machine also has `dotfiles/.config/environment.d/ssh.conf` (`SSH_AUTH_SOCK=${XDG_RUNTIME_DIR}/gcr/ssh`).
That file is in `.git/info/exclude` there, so it is **not** in this branch.

On Arch, `dotfiles/.bashrc` (search for `If on arch linux, setup the SSH_AUTH_SOCK`) still sets `SSH_AUTH_SOCK=$XDG_RUNTIME_DIR/ssh-agent.socket` and runs `ssh-add`.
That socket comes from the unit this branch deletes.

## Goal

After this branch is merged, the Arch machine must still have a working SSH agent in shells and in GUI apps, and `git push` over SSH must work.
Pick one of these outcomes:

1. **Move Arch to gcr as well (preferred if it works).** Use `gcr-ssh-agent.socket` and update the Arch block in `.bashrc` to use `$XDG_RUNTIME_DIR/gcr/ssh`.
2. **Keep the old agent on Arch.** Keep the unit file in the repo and drop its deletion from this branch.

## Steps

1. Record the current state before you change anything:
   ```sh
   echo "$SSH_AUTH_SOCK"; echo "$XDG_CURRENT_DESKTOP"
   systemctl --user status ssh-agent.service gcr-ssh-agent.socket --no-pager
   ls -la ~/.config/systemd/user/ ~/.config/systemd/user/default.target.wants/
   ssh-add -l
   pacman -Q gcr-4 gnome-keyring kwallet 2>&1
   ```
2. Fetch and check out the branch: `git fetch origin && git switch wip/gcr-ssh-agent`.
3. Re-stow: `make dotfiles`. Remove any dangling symlinks it leaves, for example `~/.config/systemd/user/ssh-agent.service` and the related link in `default.target.wants/`.
4. For outcome 1:
   - Install `gcr-4` if it is missing. Run `systemctl --user enable --now gcr-ssh-agent.socket`.
   - Run `systemctl --user disable --now ssh-agent.service` if it is still enabled.
   - Edit the Arch block in `dotfiles/.bashrc` to export `SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/gcr/ssh"`. Keep the `ssh-add` line only if keys do not load in another way.
   - If the desktop is not KDE Plasma, `plasma-workspace/env/` has no effect. Set the socket for GUI apps with `~/.config/environment.d/` instead. Do not commit that file, because it is excluded on the work machine too.
5. For outcome 2: run `git restore --source=develop -- dotfiles/.config/systemd/user/ssh-agent.service` and commit that.
6. Check Python keyring: `python -c "import keyring; print(keyring.get_keyring())"`. If no Secret Service provider runs (gnome-keyring or kwallet), tell the user. Do not delete the file without approval.
7. Check the result in a **new** login shell and, if possible, after you log out and log in again:
   ```sh
   echo "$SSH_AUTH_SOCK"; ssh-add -l; ssh -T git@github.com
   ```
8. Make sure the `.bashrc` change still works on Pop!_OS (Ubuntu) and Raspbian. Change only the code in the `DISTRO = "arch"` branch.

## Commit and report

- Commit fixes to `wip/gcr-ssh-agent` with plain imperative messages (no `feat:` prefixes). Push the branch.
- Report to the user: the outcome you picked, the commands you ran, the output of step 7, and anything you could not verify.
- Delete this file (`ARCH-SSH-AGENT.md`) in the final commit before the merge to `develop`.
