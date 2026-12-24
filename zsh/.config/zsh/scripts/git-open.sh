#!/usr/bin/env bash

# Check whether we are inside a Git repository
if ! git rev-parse --is-inside-work-tree &>/dev/null; then
    echo "Error: Not inside a Git repository." >&2
    exit 1
fi

# Get the remote URL (prefer origin)
remote=$(git remote get-url origin 2>/dev/null)

# Fall back to the first available remote
if [[ -z "$remote" ]]; then
    first_remote=$(git remote | head -n 1)
    [[ -n "$first_remote" ]] && remote=$(git remote get-url "$first_remote")
fi

if [[ -z "$remote" ]]; then
    echo "Error: No Git remote configured." >&2
    exit 1
fi

# Convert SSH URLs to HTTPS URLs
case "$remote" in
git@*:*)
    remote=${remote#git@}
    remote=${remote/:/\/}
    remote="https://$remote"
    ;;
ssh://*)
    remote=${remote#ssh://}
    remote=${remote#*@}
    remote="https://$remote"
    ;;
esac

# Remove trailing .git
remote=${remote%.git}

# Open in default browser
if [[ "$OSTYPE" == darwin* ]]; then
    open "$remote"
else
    xdg-open "$remote"
fi
