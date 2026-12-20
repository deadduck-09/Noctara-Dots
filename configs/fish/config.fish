if status is-interactive
    # Commands to run in interactive sessions can go here
    #
    set fish_greeting
end

if status is-interactive
    pokefetch
end

starship init fish | source


# Added by Antigravity CLI installer
set -gx PATH "/home/gigi/.local/bin" $PATH

# opencode
fish_add_path /home/gigi/.opencode/bin
