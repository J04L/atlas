#!/usr/bin/env bash
# Reads a Bash command the agent is about to run and lists the git calls in
# it. Source it; it only defines functions and does not change shell options.
#
# atlas_git_calls '<command>' [folder]
#   Prints one line per git call found:
#     <subcommand>\t<folder>\t<rest>
#   - folder: where the call runs, as written: the folders of the `cd` and
#     `pushd` before it, then the -C folders, combined like git does (a
#     relative one is taken from the previous one, an absolute one starts
#     over). Empty without cd or -C: the folder the command starts in. It is
#     not resolved against [folder]: the caller does that.
#   - folder `?`: it is not known. The cd, pushd or -C has an expansion ($x,
#     ${x}, $(...), backticks) or a pattern (* ? [ {), or is one of `cd -`,
#     popd, `pushd` alone, ~user, two folders, an unknown option; or the
#     folder depends on which branch runs (a cd inside if, for, while, case
#     or a function, or after ||). A later cd to an absolute folder makes it
#     known again. A ~ at the start and `cd` alone are the home folder. A $
#     inside single quotes is text. Every other cd is taken to work, as in
#     `cd /r || exit 1`. CDPATH is not looked at.
#   - rest: the arguments after the subcommand with quotes removed, joined by
#     single spaces, so `git commit -m "a; b"` gives `-m a; b`. Redirections
#     are left out, $(...) and backticks become `$()`. Tabs and newlines
#     become spaces.
#   A first line with a lone `?` means that the command could not be read to
#   the end: a quote, $( or ( that is never closed, or more than 8 levels of
#   nesting (bash -c, eval, parentheses, $(...)). The calls read until then
#   follow. It always returns 0.
#
# What it reads:
#   - Pieces split by ; && || | & and newlines, also inside ( ), { }, $( ),
#     backticks, <( ), if, for, while, case and functions. Only { } and eval
#     pass their cd on to what comes after; ( ), $( ), bash -c, each part of
#     a pipeline and a list sent to the background do not.
#   - The text of bash -c, sh -c, zsh -c and eval, with the same rules.
#   - VAR=value and the wrappers env, command, time, nohup, exec and nice are
#     dropped. Behind any other program, the words `git ...` without quotes
#     count as a call (timeout 60 git commit, but also echo git commit);
#     inside a quoted argument they do not (grep "git commit").
#   - The body of a here-doc is text, also its $(...), unless it goes to bash,
#     sh or zsh, directly or through a pipe: then it is read like bash -c,
#     and its calls may come out after later ones. A <<< string too.
#   - A git alias (`git config alias.<name>`, looked up in [folder] or the
#     current folder, plus the -C folder) is replaced by its first word; one
#     that runs a shell command (!...) is read like bash -c.
#   - Scripts that the command runs are never read.
#
# How it works: _atlas_cmd_scan holds the text (s) and the position (i), and
# _atlas_cmd_list reads a list of commands from there, calling itself for
# each nested one. The other functions change the variables of those two
# (bash dynamic scope). In a word, the byte \1 marks what is only known when
# the command runs: it goes before each expansion and unquoted pattern, stays
# when the word is read again (bash -c), and is removed from the output.

atlas_git_calls() {
  local _ATLAS_UNREAD=0 _ATLAS_CDIR_OUT="" REPLY=""
  local -a _ATLAS_CALLS=()
  _atlas_cmd_scan "${1-}" "${2-}" 0 ""
  if [ "$_ATLAS_UNREAD" = 1 ]; then printf '?\n'; fi
  if [ "${#_ATLAS_CALLS[@]}" -gt 0 ]; then printf '%s\n' "${_ATLAS_CALLS[@]}"; fi
  return 0
}

# _atlas_cmd_scan <text> <folder> <depth> <cd folder>: reads a whole text.
# The cd folder at its end is left in _ATLAS_CDIR_OUT.
_atlas_cmd_scan() {
  local s="$1" folder="$2" depth="$3" cdir="${4-}"
  local LC_ALL=C
  local n=${#s} i=0
  # paren: inside some ( ) or $( ). comsub: the innermost is a $( ).
  local paren=0 comsub=0
  # Here-docs and <<< strings seen so far. hdstate: wait (body not reached),
  # read, or done. hdfeed: 1 if a shell that runs in hddir reads it.
  local hdn=0 hdbase=0
  local -a hdend=() hdtabs=() hdquoted=() hdstate=() hdbody=() hdfeed=() hddir=()
  _ATLAS_CDIR_OUT="$cdir"
  if [ "$depth" -gt 8 ]; then _ATLAS_UNREAD=1; return 0; fi
  _atlas_cmd_list "" ""
  return 0
}

# _atlas_cmd_list <end> <first here-doc of its stdin, or empty> [for]: reads
# commands from i until <end>: empty (the end of the text), `)`, `}`, fi,
# done or esac. The folder after it is left in _ATLAS_CDIR_OUT.
_atlas_cmd_list() {
  local end="$1" pbase="$2"
  # cdir: the folder now. startdir and listdir: the one where the current
  # piece and the current list started. alt (if hasalt): the one if what is
  # before || worked. branch and out: where each branch starts, and the folder
  # common to the branches already read.
  local cdir="$cdir"
  local startdir="$cdir" listdir="$cdir" alt="" hasalt=0
  local branch="$cdir" out=$'\n' haselse=0
  # psep: the separator before this piece. pstart: the first here-doc of this
  # pipeline.
  local psep=";" pstart="${pbase:-$hdn}"
  # The words of this piece, and whether each one had quotes. target: the
  # current word belongs to a redirection. first: a reserved word is possible
  # here. has: the piece has something. func: 1 after `name()`, 2 after
  # `function`. cond: inside [[ ]].
  local -a words=() wquoted=()
  local word="" inword=0 quoted=0 target="" first=1 has=0 func=0 cond=0 stop=0
  local q c nx
  if [ "${3-}" = for ]; then words=(for); wquoted=(0); first=0; has=1; fi
  if [ "$end" = esac ]; then _atlas_cmd_pattern ';'; fi
  while [ "$stop" = 0 ] && [ "$i" -lt "$n" ]; do
    q="${s:i:256}"
    c="${q%%[!A-Za-z0-9_.,/:=+@%^-]*}"
    if [ -n "$c" ]; then word+="$c"; inword=1; i=$((i + ${#c})); continue; fi
    c="${q:0:1}"
    nx="${q:1:1}"
    if [ "$cond" = 1 ] && [[ $c == [\ $'\t\n'\;\&\|\(\)\<\>] ]]; then
      if [ "$word" = ']]' ] && [ "$quoted" = 0 ]; then cond=0
      elif [[ $c == [[:space:]] ]]; then _atlas_cmd_word || true; i=$((i + 1)); continue
      else word+="$c"; inword=1; i=$((i + 1)); continue
      fi
    fi
    case "$c" in
      ' ' | $'\t')
        _atlas_cmd_word || continue
        i=$((i + 1)) ;;
      $'\n')
        _atlas_cmd_word || continue
        i=$((i + 1))
        # `case x` and `f()` go on in the next line.
        if [ "$func" != 1 ] && [ "${words[0]-}" != case ]; then _atlas_cmd_piece ';'; fi
        _atlas_cmd_bodies ;;
      ';')
        _atlas_cmd_word || continue
        _atlas_cmd_piece ';'
        i=$((i + 1))
        if [[ $nx == [\;\&\|] ]]; then
          i=$((i + 1))
          if [[ $q == ';;&'* ]]; then nx='&'; i=$((i + 1)); fi
          if [ "$end" = esac ]; then _atlas_cmd_pattern "$nx"; fi
        fi ;;
      '\')
        if [ "$nx" != $'\n' ]; then word+="$nx"; inword=1; quoted=1; fi
        i=$((i + 2)) ;;
      "'") _atlas_cmd_squote ;;
      '"') _atlas_cmd_dquote ;;
      '$') _atlas_cmd_dollar ;;
      '`') _atlas_cmd_backtick ;;
      '(')
        _atlas_cmd_paren ;;
      ')')
        _atlas_cmd_word || continue
        _atlas_cmd_piece ';'
        if [ "$end" = ')' ]; then stop=1; i=$((i + 1))
        elif [ "$paren" = 1 ]; then stop=1
        else i=$((i + 1))
        fi ;;
      '{')
        if [ "$inword" = 1 ] || [[ $nx == [!$' \t\n;&|()<>'] ]]; then word+=$'\1'; fi
        word+='{'; inword=1; i=$((i + 1)) ;;
      '[')
        if [ "$inword$first" = 01 ] && [[ $q == '[['[[:space:]]* ]]; then
          cond=1; word='[['; inword=1; i=$((i + 2))
        else
          word+=$'\1['; inword=1; i=$((i + 1))
        fi ;;
      '*' | '?')
        word+=$'\1'"$c"; inword=1; i=$((i + 1)) ;;
      '#')
        if [ "$inword" = 0 ]; then _atlas_cmd_comment
        else word+='#'; i=$((i + 1))
        fi ;;
      '&')
        _atlas_cmd_word || continue
        case "$nx" in
          '&') _atlas_cmd_piece '&&'; i=$((i + 2)) ;;
          '>')
            target=file; has=1; i=$((i + 2))
            if [ "${s:i:1}" = '>' ]; then i=$((i + 1)); fi ;;
          '|' | '!') _atlas_cmd_piece '&'; i=$((i + 2)) ;; # zsh: & and disown
          *) _atlas_cmd_piece '&'; i=$((i + 1)) ;;
        esac ;;
      '|')
        _atlas_cmd_word || continue
        case "$nx" in
          '|') _atlas_cmd_piece '||'; i=$((i + 2)) ;;
          '&') _atlas_cmd_piece '|'; i=$((i + 2)) ;;
          *) _atlas_cmd_piece '|'; i=$((i + 1)) ;;
        esac ;;
      '<' | '>')
        _atlas_cmd_redirect ;;
      '~')
        if [ "$inword" = 1 ]; then word+='~'
        elif [ -n "${HOME-}" ] && [[ -z $nx || $nx == [$'/ \t\n;&|()<>'] ]]; then word="$HOME"
        else word=$'\1~'
        fi
        inword=1; i=$((i + 1)) ;;
      *)
        word+="$c"; inword=1; i=$((i + 1)) ;;
    esac
  done
  if [ "$stop" = 0 ]; then
    if [ "$cond" = 1 ] && [ "$word" != ']]' ]; then _ATLAS_UNREAD=1; fi
    _atlas_cmd_word || true
    _atlas_cmd_piece ';'
    if [ "$end" = ')' ]; then _ATLAS_UNREAD=1; fi
  fi
  case "$end" in
    fi | done | esac)
      _atlas_cmd_merge
      if [ "$haselse" = 0 ]; then cdir="$branch"; _atlas_cmd_merge; fi
      cdir="$out" ;;
  esac
  _ATLAS_CDIR_OUT="$cdir"
  return 0
}

# A branch ends in cdir: if not all of them end in the same folder, it is
# not known.
_atlas_cmd_merge() {
  if [ "$out" = $'\n' ]; then out="$cdir"
  elif [ "$out" != "$cdir" ]; then out='?'
  fi
  return 0
}

# Ends the current word: a redirection target, a reserved word or an argument.
# Returns 1 if the caller has to look at i and stop again: a nested list was
# read, or this one ended.
_atlas_cmd_word() {
  [ "$inword" = 1 ] || return 0
  local w="$word" wq="$quoted" t="$target"
  word=""; inword=0; quoted=0; target=""; has=1
  case "$t" in
    "") ;;
    file) return 0 ;;
    *) _atlas_cmd_heredoc "$t" "$w" "$wq"; return 0 ;;
  esac
  if [ "$func" = 2 ]; then func=1; first=1; return 0; fi
  if [ "$wq" = 0 ] && [ "$first" = 1 ]; then
    case "$w" in
      "$end") stop=1; return 1 ;;
      '{') _atlas_cmd_open '}'; return 1 ;;
      if) _atlas_cmd_open fi; return 1 ;;
      while | until) _atlas_cmd_open 'done'; return 1 ;;
      for | select) _atlas_cmd_open 'done' for; return 1 ;;
      function) func=2; first=0; return 0 ;;
      then | do) branch="$cdir"; return 0 ;;
      elif | else)
        _atlas_cmd_merge
        cdir="$branch"; startdir="$cdir"; listdir="$cdir"
        if [ "$w" = else ]; then haselse=1; fi
        return 0 ;;
      '!' | coproc | fi | 'done' | esac | '}') return 0 ;;
      time) ;;
      *) first=0 ;;
    esac
  elif [ "$wq" = 0 ] && [ "$w" = in ] && [ "${#words[@]}" = 2 ] && [ "${words[0]}" = case ]; then
    words=(); wquoted=()
    _atlas_cmd_open esac
    return 1
  else
    first=0
  fi
  words+=("$w"); wquoted+=("$wq")
  return 0
}

# _atlas_cmd_open <end> [for]: reads a nested list that runs in this shell.
_atlas_cmd_open() {
  local base=""
  if [ "$psep" = '|' ] || [ -n "$pbase" ]; then base="$pstart"; fi
  first=0
  _atlas_cmd_list "$1" "$base" "${2-}"
  # The body of a function runs later, or never.
  if [ "$func" = 1 ] && [ "$_ATLAS_CDIR_OUT" != "$cdir" ]; then _ATLAS_CDIR_OUT='?'; fi
  func=0
  cdir="$_ATLAS_CDIR_OUT"
  return 0
}

# _atlas_cmd_sub <( or $>: reads a list in a subshell, after its parenthesis
# and until the one that closes it. With $ it is a substitution: the
# here-docs waiting outside have their body outside.
_atlas_cmd_sub() {
  local depth=$((depth + 1)) hdbase="$hdbase" paren=1 comsub=0 base=""
  if [ "$depth" -gt 8 ]; then _ATLAS_UNREAD=1; i=$n; return 0; fi
  if [ "$1" = '$' ]; then comsub=1; hdbase=$hdn
  elif [ "$psep" = '|' ] || [ -n "$pbase" ]; then base="$pstart"
  fi
  _atlas_cmd_list ')' "$base"
  return 0
}

# _atlas_cmd_piece <separator that ends it: ; && || | &>: runs the current
# piece and works out the folder for the next one.
_atlas_cmd_piece() {
  local sep="$1"
  target=""
  [ "$has" = 1 ] || return 0
  if [ "${#words[@]}" -gt 0 ]; then _atlas_cmd_run; fi
  words=(); wquoted=(); first=1; has=0; func=0
  # Each part of a pipeline is a subshell.
  if [ "$sep" = '|' ] || [ "$psep" = '|' ]; then cdir="$startdir"; fi
  psep="$sep"
  [ "$sep" != '|' ] || return 0
  pstart="${pbase:-$hdn}"
  # What is after || runs where the list was if what is before it failed.
  if [ "$hasalt" = 1 ]; then
    if [ "$cdir" = "$startdir" ]; then cdir="$alt"
    elif [ "$cdir" != "$alt" ]; then cdir='?'
    fi
    hasalt=0
  fi
  case "$sep" in
    '||') alt="$cdir"; hasalt=1; cdir="$startdir" ;;
    '&') cdir="$listdir" ;; # the list ran in the background
    ';') listdir="$cdir" ;;
  esac
  startdir="$cdir"
  return 0
}

# A `(`: a subshell, ((...)), `name()`, or part of a word: a=(...), @(a|b).
_atlas_cmd_paren() {
  local old
  if [ "$inword" = 1 ]; then
    case "$quoted$first$word" in
      '01!' | 01if | 01then | 01elif | 01else | 01while | 01until | 01do | 01for | 01time | '01{')
        _atlas_cmd_word || true
        return 0 ;;
    esac
  fi
  if [[ $word != *= ]] && [ $((${#words[@]} + inword)) = 1 ] &&
    [[ ${s:i:64} =~ ^\([[:space:]]*\) ]]; then
    i=$((i + ${#BASH_REMATCH[0]}))
    words=(); wquoted=(); word=""; inword=0; quoted=0
    func=1; first=1; has=1
    return 0
  fi
  if [ "$inword" = 1 ]; then
    old="$word"
    i=$((i + 1))
    _atlas_cmd_text
    word="$old"$'\1()'
    return 0
  fi
  has=1
  if [ "${s:i+1:1}" = '(' ] && { [ "$first" = 1 ] || [ "${words[0]-}" = for ]; }; then
    i=$((i + 2))
    if _atlas_cmd_arith; then
      first=0
      if [ "${words[0]-}" = for ]; then words=(); wquoted=(); first=1; fi
      return 0
    fi
    i=$((i - 2))
  fi
  i=$((i + 1))
  first=0; func=0
  _atlas_cmd_sub '('
  return 0
}

# Reads ((...)) after its two parentheses. Returns 1, with everything as it
# was, if it is not arithmetic but two nested subshells.
_atlas_cmd_arith() {
  local i0="$i" hdn0="$hdn" calls0=${#_ATLAS_CALLS[@]} unread0="$_ATLAS_UNREAD"
  local word="" inword=0 quoted=0
  _atlas_cmd_text
  if [ "${s:i:1}" = ')' ] && [ "$_ATLAS_UNREAD" = "$unread0" ]; then i=$((i + 1)); return 0; fi
  i="$i0"; hdn="$hdn0"; _ATLAS_UNREAD="$unread0"
  _ATLAS_CALLS=("${_ATLAS_CALLS[@]:0:calls0}")
  return 1
}

# Reads text until the `)` that closes it. It is not commands, but it can
# have quotes, comments and substitutions.
_atlas_cmd_text() {
  local level=0 q c
  while [ "$i" -lt "$n" ]; do
    q="${s:i:256}"
    q="${q%%[\\\'\"\$\`()#]*}"
    i=$((i + ${#q}))
    c="${s:i:1}"
    case "$c" in
      '\') i=$((i + 2)) ;;
      "'") _atlas_cmd_squote ;;
      '"') _atlas_cmd_dquote ;;
      '$') _atlas_cmd_dollar ;;
      '`') _atlas_cmd_backtick ;;
      '(') level=$((level + 1)); i=$((i + 1)) ;;
      ')')
        i=$((i + 1))
        if [ "$level" = 0 ]; then return 0; fi
        level=$((level - 1)) ;;
      '#')
        if [[ ${s:i-1:1} == [[:space:]] ]]; then _atlas_cmd_comment; else i=$((i + 1)); fi ;;
    esac
  done
  _ATLAS_UNREAD=1
  return 0
}

# _atlas_cmd_pattern <; & |>: in a case, before each pattern. Ends the branch
# before it and reads the pattern until its `)`, or the esac. After ;& and the
# like (& or |) the next branch may run after the one before.
_atlas_cmd_pattern() {
  _atlas_cmd_merge
  if [ "$1" = ';' ] || [ "$cdir" = "$branch" ]; then cdir="$branch"; else cdir='?'; fi
  startdir="$cdir"; listdir="$cdir"
  while [ "$i" -lt "$n" ]; do
    case "${s:i:1}" in
      [[:space:]]) i=$((i + 1)) ;;
      '#') _atlas_cmd_comment ;;
      *) break ;;
    esac
  done
  if [[ ${s:i:5} =~ ^esac($|[[:space:]\;\&\|\)\<\>]) ]]; then i=$((i + 4)); stop=1; return 0; fi
  if [ "${s:i:1}" = '(' ]; then i=$((i + 1)); fi
  _atlas_cmd_text
  word=""; inword=0; quoted=0
  return 0
}

# Skips a comment, up to its newline.
_atlas_cmd_comment() {
  local q
  while [ "$i" -lt "$n" ]; do
    q="${s:i:256}"
    q="${q%%$'\n'*}"
    i=$((i + ${#q}))
    if [ "${s:i:1}" = $'\n' ]; then return 0; fi
  done
  return 0
}

# '...'
_atlas_cmd_squote() {
  local q="${s:i+1}"
  inword=1; quoted=1
  if [[ $q != *"'"* ]]; then _ATLAS_UNREAD=1; i=$n; return 0; fi
  q="${q%%\'*}"
  word+="$q"
  i=$((i + ${#q} + 2))
  return 0
}

# "...": \ escapes $ ` " \ and newline.
_atlas_cmd_dquote() {
  local q c
  inword=1; quoted=1
  i=$((i + 1))
  while [ "$i" -lt "$n" ]; do
    # Jump over plain text in one step (long commit messages).
    q="${s:i:1024}"
    q="${q%%[\"\\\`\$]*}"
    word+="$q"
    i=$((i + ${#q}))
    c="${s:i:1}"
    case "$c" in
      '"') i=$((i + 1)); return 0 ;;
      '\')
        case "${s:i+1:1}" in
          '$' | '`' | '"' | '\') word+="${s:i+1:1}" ;;
          $'\n') ;;
          *) word+="\\${s:i+1:1}" ;;
        esac
        i=$((i + 2)) ;;
      '`') _atlas_cmd_backtick '"' ;;
      '$') _atlas_cmd_dollar '"' ;;
    esac
  done
  _ATLAS_UNREAD=1
  return 0
}

# $'...'
_atlas_cmd_ansi() {
  local c
  quoted=1
  while [ "$i" -lt "$n" ]; do
    c="${s:i:1}"
    case "$c" in
      "'") i=$((i + 1)); return 0 ;;
      '\')
        c="${s:i+1:1}"
        case "$c" in
          n) word+=$'\n' ;;
          t) word+=$'\t' ;;
          "'" | '"' | '\' | '?') word+="$c" ;;
          *) word+=$'\1\\'"$c" ;; # not worked out
        esac
        i=$((i + 2)) ;;
      *) word+="$c"; i=$((i + 1)) ;;
    esac
  done
  _ATLAS_UNREAD=1
  return 0
}

# _atlas_cmd_dollar ["]: what starts with $, inside "..." or not.
_atlas_cmd_dollar() {
  local nx="${s:i+1:1}"
  inword=1
  case "$nx" in
    '(')
      if [ "${s:i+2:1}" = '(' ]; then
        i=$((i + 3))
        if _atlas_cmd_arith; then word+=$'\1$()'; return 0; fi
        i=$((i - 3))
      fi
      i=$((i + 2))
      _atlas_cmd_sub '$'
      word+=$'\1$()' ;;
    '{')
      i=$((i + 2))
      _atlas_cmd_param "${1-}" ;;
    "'")
      if [ -n "${1-}" ]; then word+='$'; i=$((i + 1))
      else i=$((i + 2)); _atlas_cmd_ansi
      fi ;;
    '"')
      if [ -n "${1-}" ]; then word+='$'; fi
      i=$((i + 1)) ;;
    [A-Za-z0-9_@*#?!$-]) word+=$'\1$'"$nx"; i=$((i + 2)) ;;
    '[') word+=$'\1$'; i=$((i + 1)) ;;
    *) word+='$'; i=$((i + 1)) ;;
  esac
  return 0
}

# _atlas_cmd_param ["]: ${...} after its brace. Inside "..." a single quote is
# text in ${x:-it's} and a quote in ${x%'}'}.
_atlas_cmd_param() {
  local q c text=0
  if [ -n "${1-}" ] && [[ ${s:i:256} =~ ^[#!]?[A-Za-z0-9_@*]+(\[[^]]*\])?:?[-+=?] ]]; then text=1; fi
  word+=$'\1${'
  while [ "$i" -lt "$n" ]; do
    q="${s:i:256}"
    q="${q%%[\\\'\"\$\`\}]*}"
    word+="$q"
    i=$((i + ${#q}))
    c="${s:i:1}"
    case "$c" in
      '}') word+='}'; i=$((i + 1)); return 0 ;;
      '\') word+="${s:i+1:1}"; i=$((i + 2)) ;;
      "'") if [ "$text" = 1 ]; then word+="'"; i=$((i + 1)); else _atlas_cmd_squote; fi ;;
      '"') _atlas_cmd_dquote ;;
      '$') _atlas_cmd_dollar "${1-}" ;;
      '`') _atlas_cmd_backtick "${1-}" ;;
    esac
  done
  _ATLAS_UNREAD=1
  return 0
}

# _atlas_cmd_backtick ["]: `...`. It ends at the next backtick without a \,
# whatever the quotes, and loses one level of \ before it is read.
_atlas_cmd_backtick() {
  local q c text=""
  i=$((i + 1))
  while [ "$i" -lt "$n" ]; do
    q="${s:i:256}"
    q="${q%%[\\\`]*}"
    text+="$q"
    i=$((i + ${#q}))
    c="${s:i:1}"
    case "$c" in
      '`')
        i=$((i + 1))
        _atlas_cmd_scan "$text" "$folder" $((depth + 1)) "$cdir"
        word+=$'\1$()'; inword=1
        return 0 ;;
      '\')
        c="${s:i+1:1}"
        if [[ $c != [\\\`\$] ]] && [ "$c" != "${1-}" ]; then text+='\'; fi
        text+="$c"
        i=$((i + 2)) ;;
    esac
  done
  _ATLAS_UNREAD=1
  return 0
}

# A redirection: < > >> >& <& <> >| << <<- <<< (and a leading fd number). Its
# target is the next word. <( ) and >( ) are part of a word.
_atlas_cmd_redirect() {
  local op="${s:i:3}"
  if [[ $op == [\<\>]\(* ]]; then
    i=$((i + 2))
    _atlas_cmd_sub '$'
    word+=$'\1'"${op:0:1}()"; inword=1
    return 0
  fi
  if [ "$quoted" = 0 ] && [[ $word =~ ^[0-9]+$ ]]; then word=""; inword=0
  else _atlas_cmd_word || return 0
  fi
  has=1; target=file
  case "$op" in
    '<<<') target=string; i=$((i + 3)) ;;
    '<<-') target=tabs; i=$((i + 3)) ;;
    '<<'*) target=heredoc; i=$((i + 2)) ;;
    '>>'* | '>&'* | '<&'* | '<>'* | '>|'*) i=$((i + 2)) ;;
    *) i=$((i + 1)) ;;
  esac
  return 0
}

# _atlas_cmd_heredoc <string | tabs | heredoc> <word> <quoted>: notes down a
# here-doc, whose word is its end, or a <<< string, whose word is its text.
_atlas_cmd_heredoc() {
  hdend[hdn]="${2//$'\1'/}"
  hdtabs[hdn]=0
  if [ "$1" = tabs ]; then hdtabs[hdn]=1; fi
  hdquoted[hdn]="$3"
  hdstate[hdn]=wait; hdbody[hdn]=""; hdfeed[hdn]=0; hddir[hdn]=""
  if [ "$1" = string ]; then hdstate[hdn]=read; hdbody[hdn]="$2"; hdquoted[hdn]=1; fi
  hdn=$((hdn + 1))
  return 0
}

# At the start of a line: reads the bodies of the here-docs of the one before.
_atlas_cmd_bodies() {
  local k
  for ((k = hdbase; k < hdn; k++)); do
    if [ "${hdstate[k]}" = wait ]; then _atlas_cmd_body "$k"; fi
  done
  return 0
}

# _atlas_cmd_body <number>: reads the body of a here-doc, or everything left if
# its end never comes (like bash). Inside $( ), bash also takes `EOF)` as the end.
_atlas_cmd_body() {
  local k="$1" end="${hdend[$1]}" line t joined=0
  local -a lines=() body=()
  if [ "$i" -lt "$n" ]; then mapfile -t lines <<< "${s:i}"; fi
  for line in "${lines[@]}"; do
    t="$line"
    if [ "${hdtabs[k]}" = 1 ]; then t="${line#"${line%%[!$'\t']*}"}"; fi
    if [ "$joined" = 0 ]; then
      if [ "$t" = "$end" ]; then i=$((i + ${#line} + 1)); break; fi
      if [ "$comsub" = 1 ] && [[ $t == "$end)"* ]]; then
        i=$((i + ${#line} - ${#t} + ${#end})); break
      fi
    fi
    body+=("$t")
    i=$((i + ${#line} + 1))
    # Without quotes in <<EOF, a \ at the end joins the next line.
    joined=0
    if [ "${hdquoted[k]}" = 0 ] && [[ $line == *'\' ]] &&
      [[ $line =~ (^|[^\\])(\\\\)*\\$ ]]; then joined=1; fi
  done
  if [ "$i" -gt "$n" ]; then i=$n; fi
  if [ "${#body[@]}" -gt 0 ]; then printf -v "hdbody[$k]" '%s\n' "${body[@]}"; fi
  hdstate[k]=read
  if [ "${hdfeed[k]}" = 1 ]; then _atlas_cmd_feed "$k" "${hddir[k]}"; fi
  return 0
}

# _atlas_cmd_feed <number> <folder>: a shell that runs in <folder> reads this
# here-doc. If its body has not been reached yet, it waits for it.
_atlas_cmd_feed() {
  local k="$1" text
  case "${hdstate[k]}" in
    wait) hdfeed[k]=1; hddir[k]="$2" ;;
    read)
      hdstate[k]=done
      text="${hdbody[k]}"
      # Without quotes in <<EOF, its $x are expanded before the shell reads it.
      if [ "${hdquoted[k]}" = 0 ]; then text="${text//\$/$'\1$'}"; fi
      _atlas_cmd_scan "$text" "$folder" $((depth + 1)) "$2" ;;
  esac
  return 0
}

# Reads the words of one piece.
_atlas_cmd_run() {
  local k=0 n=${#words[@]} x joined here="$cdir"
  while [ "$k" -lt "$n" ]; do
    x="${words[k]//$'\1'/}"
    if [[ $x =~ ^[A-Za-z_][A-Za-z0-9_]*(\[[^]]*\])?\+?= ]]; then
      k=$((k + 1)); continue
    fi
    case "$x" in
      builtin) k=$((k + 1)) ;;
      env)
        k=$((k + 1))
        while [ "$k" -lt "$n" ]; do
          case "${words[k]}" in
            -i | -0 | - | --ignore-environment | --null | --unset=* | -u?*) k=$((k + 1)) ;;
            -u | --unset) k=$((k + 2)) ;;
            -C | --chdir) _atlas_cmd_join "$here" "${words[k+1]-}"; here="$REPLY"; k=$((k + 2)) ;;
            --chdir=*) _atlas_cmd_join "$here" "${words[k]#*=}"; here="$REPLY"; k=$((k + 1)) ;;
            --) k=$((k + 1)); break ;;
            -*) _atlas_cmd_hidden "$k"; return 0 ;;
            *=*) k=$((k + 1)) ;;
            *) break ;;
          esac
        done ;;
      command)
        k=$((k + 1))
        while [ "$k" -lt "$n" ]; do
          case "${words[k]}" in
            -p) k=$((k + 1)) ;;
            -*[vV]*) return 0 ;;
            --) k=$((k + 1)); break ;;
            -*) _atlas_cmd_hidden "$k"; return 0 ;;
            *) break ;;
          esac
        done ;;
      time)
        k=$((k + 1))
        while [ "$k" -lt "$n" ]; do
          case "${words[k]}" in
            -p) k=$((k + 1)) ;;
            --) k=$((k + 1)); break ;;
            -*) _atlas_cmd_hidden "$k"; return 0 ;;
            *) break ;;
          esac
        done ;;
      nohup)
        k=$((k + 1))
        if [ "${words[k]-}" = -- ]; then k=$((k + 1)); fi ;;
      exec)
        k=$((k + 1))
        while [ "$k" -lt "$n" ]; do
          case "${words[k]}" in
            -a) k=$((k + 2)) ;;
            --) k=$((k + 1)); break ;;
            -[cl] | -cl | -lc) k=$((k + 1)) ;;
            -*) _atlas_cmd_hidden "$k"; return 0 ;;
            *) break ;;
          esac
        done ;;
      nice)
        k=$((k + 1))
        while [ "$k" -lt "$n" ]; do
          case "${words[k]}" in
            -n | --adjustment) k=$((k + 2)) ;;
            -n?* | -[0-9]* | --adjustment=*) k=$((k + 1)) ;;
            --) k=$((k + 1)); break ;;
            -*) _atlas_cmd_hidden "$k"; return 0 ;;
            *) break ;;
          esac
        done ;;
      *) break ;;
    esac
  done
  [ "$k" -lt "$n" ] || return 0
  k=$((k + 1))
  case "$x" in
    git | */git)
      _atlas_cmd_git "${words[@]:k}" ;;
    bash | sh | zsh | */bash | */sh | */zsh)
      _atlas_cmd_shell "$k" ;;
    eval)
      if [ "$k" -lt "$n" ]; then
        printf -v joined '%s ' "${words[@]:k}"
        _atlas_cmd_scan "${joined% }" "$folder" $((depth + 1)) "$here"
        cdir="$_ATLAS_CDIR_OUT"
      fi ;;
    cd | pushd)
      _atlas_cmd_cd "$x" "${words[@]:k}" ;;
    popd)
      cdir='?' ;;
    for | case | '[[')
      ;;
    *)
      _atlas_cmd_hidden "$k" ;;
  esac
  return 0
}

# _atlas_cmd_join <folder> <path>: leaves in REPLY where <path> leads from
# <folder>, or `?` if it is not known.
_atlas_cmd_join() {
  if [[ $2 == *[$'\1\t\n']* ]]; then REPLY='?' # tabs and newlines cannot be printed
  elif [ -z "$2" ]; then REPLY="$1"
  elif [[ $2 == /* ]] || [ -z "$1" ]; then REPLY="$2"
  elif [ "$1" = '?' ]; then REPLY='?'
  else REPLY="${1%/}/$2"
  fi
  return 0
}

# _atlas_cmd_cd <cd|pushd> <arguments...>: moves cdir like the shell would.
_atlas_cmd_cd() {
  local name="$1"
  shift
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --) shift; break ;;
      -[LPe] | -[LPe][LPe] | -[LPe][LPe][LPe])
        if [ "$name" != cd ]; then cdir='?'; return 0; fi
        shift ;;
      -?*) cdir='?'; return 0 ;;
      *) break ;;
    esac
  done
  if [ "$#" = 0 ] && [ "$name" = cd ]; then cdir="${HOME:-?}"; return 0; fi
  if [ "$#" != 1 ]; then cdir='?'; return 0; fi
  case "$1" in
    - | +[0-9]* | -[0-9]*) cdir='?'; return 0 ;;
  esac
  _atlas_cmd_join "$cdir" "$1"
  cdir="$REPLY"
  return 0
}

# _atlas_cmd_shell <number of its first argument>: bash, sh or zsh. It runs the
# text of -c, or what comes in on stdin; a script is not read.
_atlas_cmd_shell() {
  local k="$1" text=0 stdin=0 j
  while [ "$k" -lt "$n" ]; do
    case "${words[k]}" in
      -o | +o | -O | +O | --rcfile | --init-file) k=$((k + 2)) ;;
      - | --) k=$((k + 1)); break ;;
      --*) k=$((k + 1)) ;;
      -*c*) text=1; k=$((k + 1)) ;;
      -*s*) stdin=1; k=$((k + 1)) ;;
      -* | +*) k=$((k + 1)) ;;
      *) break ;;
    esac
  done
  if [ "$text" = 1 ]; then
    if [ "$k" -lt "$n" ]; then
      _atlas_cmd_scan "${words[k]}" "$folder" $((depth + 1)) "$here"
    fi
  elif [ "$stdin" = 1 ] || [ "$k" -ge "$n" ] || [ "${words[k]}" = /dev/stdin ]; then
    for ((j = pstart; j < hdn; j++)); do _atlas_cmd_feed "$j" "$here"; done
  else
    _atlas_cmd_hidden "$k"
  fi
  return 0
}

# _atlas_cmd_hidden <number of a word>: behind a program this reader does not
# know (timeout 60, xargs, find -exec), git or a shell written without quotes
# may run.
_atlas_cmd_hidden() {
  local k
  for ((k = $1; k < n; k++)); do
    [ "${wquoted[k]}" = 0 ] || continue
    case "${words[k]}" in
      git | */git) _atlas_cmd_git "${words[@]:k+1}" ;;
      bash | sh | zsh | */bash | */sh | */zsh) _atlas_cmd_shell $((k + 1)); return 0 ;;
    esac
  done
  return 0
}

# Reads a git call: <words after git...>. Adds a line to _ATLAS_CALLS.
_atlas_cmd_git() {
  local -a w=("$@") cfg=() rest=() parts=()
  local k=0 n=$# x dir="$here" where sub val line seen=" " tries=0
  while [ "$k" -lt "$n" ]; do
    x="${w[k]}"
    case "$x" in
      -C) _atlas_cmd_join "$dir" "${w[k+1]-}"; dir="$REPLY"; k=$((k + 2)) ;;
      -c) cfg+=(-c "${w[k+1]-}"); k=$((k + 2)) ;;
      --git-dir | --work-tree | --namespace | --super-prefix | --config-env | --attr-source)
        k=$((k + 2)) ;;
      -*) k=$((k + 1)) ;;
      *) break ;;
    esac
  done
  [ "$k" -lt "$n" ] || return 0
  sub="${w[k]//$'\1'/}"
  rest=("${w[@]:k+1}")
  case "$dir" in
    '' | '?') where="${folder:-.}" ;;
    /*) where="$dir" ;;
    *) where="${folder:-.}/$dir" ;;
  esac
  while [ "$tries" -lt 10 ] && [[ $seen != *" $sub "* ]]; do
    tries=$((tries + 1))
    seen+="$sub "
    val="$(git "${cfg[@]}" -C "$where" config --get "alias.$sub" 2>/dev/null)" || break
    if [[ $val == '!'* ]]; then
      # A shell command: git adds the arguments at its end.
      val="${val#!}"
      for x in "${rest[@]}"; do val+=" '${x//\'/\'\\\'\'}'"; done
      _atlas_cmd_scan "$val" "$folder" $((depth + 1)) "$dir"
      return 0
    fi
    read -r -a parts <<< "$val"
    [ "${#parts[@]}" -gt 0 ] || break
    sub="${parts[0]}"
    rest=("${parts[@]:1}" "${rest[@]}")
  done
  # Each field on one line: tabs and newlines inside become spaces.
  line=""
  if [ "${#rest[@]}" -gt 0 ]; then printf -v line '%s ' "${rest[@]}"; line="${line% }"; fi
  line="${line//$'\1'/}"
  sub="${sub//[$'\t\n']/ }"
  line="${line//[$'\t\n']/ }"
  _ATLAS_CALLS+=("$sub"$'\t'"$dir"$'\t'"$line")
  return 0
}
