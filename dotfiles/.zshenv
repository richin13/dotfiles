# Make zsh behave like bash for non-interactive agent shells (Claude Code, Codex):
# agents write bash, and zsh doesn't word-split unquoted vars by default.
[[ ! -o interactive && ( -n $CLAUDECODE || -n $CODEX_THREAD_ID || -n $PI_CODING_AGENT ) ]] &&
  setopt sh_word_split no_nomatch no_equals
