# zsh in Aevum Terminal starts with ZDOTDIR set to this folder (../shell): our .zshrc comes
# first and then reads the user's own, which overrides it. The user's files stay where they are.
aevum_dir=$ZDOTDIR
if [[ -n $AEVUM_ZSH_USER ]]; then export ZDOTDIR=$AEVUM_ZSH_USER; else unset ZDOTDIR; fi
unset AEVUM_ZSH_USER

[[ -r ${ZDOTDIR:-$HOME}/.zshenv ]] && source ${ZDOTDIR:-$HOME}/.zshenv

if [[ -o interactive ]]; then
    aevum_user_dir=${ZDOTDIR-}    # their .zshenv may have moved it
    ZDOTDIR=$aevum_dir            # so that our .zshrc is read
fi
unset aevum_dir
