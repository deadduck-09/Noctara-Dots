if status is-interactive
    # Commands to run in interactive sessions can go here
    #
    set fish_greeting
end

if status is-interactive
    pokefetch
end

starship init fish | source

# Aliases
alias uu "sudo pacman -Syu"
alias uup "paru -Syu --noconfirm"
alias ff "fastfetch"
alias yt "phaenna"
alias td "npx torlnk"
alias np "~/.local/bin/noctalia-preset.py save"

# Added by Antigravity CLI installer
set -gx PATH "/home/gigi/.local/bin" $PATH

# opencode
fish_add_path /home/gigi/.opencode/bin
