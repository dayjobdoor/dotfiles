# `zsh -lc cmd` (agents) does not read this file, but `zsh -lic cmd` does, so guard like .zlogin.
[[ -o interactive && -z ${ZSH_EXECUTION_STRING-} ]] || return
fastfetch
