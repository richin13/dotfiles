# Use the gcr SSH agent only where its socket exists (Pop!_OS); Arch keeps ssh-agent.service
if [ -S "$XDG_RUNTIME_DIR/gcr/ssh" ]; then
  export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/gcr/ssh"
  unset SSH_ASKPASS SSH_ASKPASS_REQUIRE
fi
