if [[ -r "$HOME/.bashrc" ]]; then
    source "$HOME/.bashrc"
fi

if [[ -t 1 && ${TERM:-dumb} != dumb ]]; then
    if [[ -n ${KONSOLE_DBUS_SESSION:-} && -r "$HOME/.local/share/rice-wallpaper-palette/konsole.osc" ]]; then
        cat -- "$HOME/.local/share/rice-wallpaper-palette/konsole.osc"
    fi
    fastfetch
    printf '\n'
    if [[ -r /usr/share/git-core/contrib/completion/git-prompt.sh ]]; then
        source /usr/share/git-core/contrib/completion/git-prompt.sh
        PS1='\[\e[1;36m\]\w\[\e[0;35m\]$(__git_ps1 " · %s") \[\e[0;36m\]❯\[\e[0m\] '
    else
        PS1='\[\e[1;36m\]\w \[\e[0;36m\]❯\[\e[0m\] '
    fi
fi
