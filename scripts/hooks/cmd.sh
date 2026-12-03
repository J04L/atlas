#!/usr/bin/env bash
# Reads a Bash command the agent is about to run and lists the git calls in
# it. Source it; it only defines functions and does not change shell options.
#
# atlas_git_calls '<command>' [folder]
#   Prints one line per git invocation found, in order:
#     <subcommand>\t<folder of -C, or empty>\t<rest>
#   - rest: the arguments after the subcommand with quotes removed, joined by
#     single spaces, so `git commit -m "a; b"` gives `-m a; b`. Redirections
#     (`>out`, `2>&1`) are left out. Tabs and newlines become spaces.
#   - folder: the -C folders as written, combined like git does (a relative
#     -C is taken from the previous one); empty without -C. It is not resolved
#     against [folder]: the caller does that. Variables are not expanded.
#   - A git alias (`git config alias.<name>`, looked up in [folder] or the
#     current folder, plus the -C folder) is replaced by its first word.
#   Simple commands are read precisely: pieces split by ; && || | & and
#   newlines, respecting quotes; leading VAR=value and the wrappers env,
#   command, time, nohup, exec and nice are dropped; the text of bash -c,
#   sh -c and eval is read with the same rules. Scripts the command runs are
#   never read.
#   If the command has something this reader cannot read safely (parentheses,
#   braces, if/for/while/case, functions, $(...), backticks, here-docs, an
#   unclosed quote, an alias that runs a shell command, an unknown wrapper
#   option), the first line is a lone `?`; the calls it could still read
#   follow. The caller decides on the safe side. It always returns 0.

atlas_git_calls() {
  local _ATLAS_UNSAFE=0
  local -a _ATLAS_CALLS=()
  _atlas_cmd_scan "${1-}" "${2-}" 0
  if [ "$_ATLAS_UNSAFE" = 1 ]; then printf '?\n'; fi
  if [ "${#_ATLAS_CALLS[@]}" -gt 0 ]; then printf '%s\n' "${_ATLAS_CALLS[@]}"; fi
  return 0
}

# Splits <text> into pieces and words; each piece goes to _atlas_cmd_run.
# The helpers below change the variables of this function (bash dynamic scope).
_atlas_cmd_scan() {
  local s="$1" folder="$2" depth="$3"
  local LC_ALL=C
  local -a words=()
  local word="" inword=0 quoted=0 drop=0 n=${#s} i=0 c nx q
  if [ "$depth" -gt 8 ]; then _ATLAS_UNSAFE=1; return 0; fi
  while [ "$i" -lt "$n" ]; do
    c="${s:i:1}"
    nx="${s:i+1:1}"
    case "$c" in
      ' ' | $'\t')
        _atlas_cmd_word
        i=$((i + 1)) ;;
      $'\n' | ';')
        _atlas_cmd_piece
        i=$((i + 1)) ;;
      '\')
        if [ "$nx" != $'\n' ]; then word+="$nx"; inword=1; quoted=1; fi
        i=$((i + 2)) ;;
      "'")
        q="${s:i+1}"
        inword=1; quoted=1
        if [[ $q != *"'"* ]]; then
          _ATLAS_UNSAFE=1; word+="$q"; i=$n
        else
          q="${q%%\'*}"; word+="$q"; i=$((i + ${#q} + 2))
        fi ;;
      '"')
        inword=1; quoted=1
        i=$((i + 1))
        _atlas_cmd_dquote ;;
      '$')
        case "$nx" in
          '(')
            _ATLAS_UNSAFE=1; _atlas_cmd_piece; i=$((i + 2)) ;;
          '{')
            _atlas_cmd_param ;;
          "'")
            inword=1; quoted=1; i=$((i + 2))
            _atlas_cmd_ansi ;;
          *)
            word+='$'; inword=1; i=$((i + 1)) ;;
        esac ;;
      '`' | '(' | ')')
        _ATLAS_UNSAFE=1
        _atlas_cmd_piece
        i=$((i + 1)) ;;
      '{' | '}')
        _ATLAS_UNSAFE=1
        if [ "$inword" = 0 ] && [[ -z $nx || $nx == [[:space:]\;\&\|] ]]; then
          _atlas_cmd_piece
        else
          word+="$c"; inword=1
        fi
        i=$((i + 1)) ;;
      '#')
        if [ "$inword" = 0 ]; then
          q="${s:i}"; q="${q%%$'\n'*}"; i=$((i + ${#q}))
        else
          word+='#'; i=$((i + 1))
        fi ;;
      '&')
        case "$nx" in
          '&' | '|')
            _atlas_cmd_piece; i=$((i + 2)) ;;
          '>')
            _atlas_cmd_word; drop=1; i=$((i + 2))
            if [ "${s:i:1}" = '>' ]; then i=$((i + 1)); fi ;;
          *)
            _atlas_cmd_piece; i=$((i + 1)) ;;
        esac ;;
      '|')
        _atlas_cmd_piece
        if [ "$nx" = '|' ] || [ "$nx" = '&' ]; then i=$((i + 2)); else i=$((i + 1)); fi ;;
      '<' | '>')
        _atlas_cmd_redirect ;;
      '~')
        if [ "$inword" = 0 ] && [[ -z $nx || $nx == [/[:space:]\;\&\|] ]]; then
          word+="${HOME-}"
        else
          word+='~'
        fi
        inword=1; i=$((i + 1)) ;;
      *)
        word+="$c"; inword=1; i=$((i + 1)) ;;
    esac
  done
  _atlas_cmd_piece
  return 0
}

# Ends the current word: keeps it, or drops it if it is a redirection target.
_atlas_cmd_word() {
  if [ "$inword" = 1 ]; then
    if [ "$drop" = 1 ]; then drop=0; else words+=("$word"); fi
  fi
  word=""; inword=0; quoted=0
  return 0
}

# Ends the current piece and reads it.
_atlas_cmd_piece() {
  _atlas_cmd_word
  drop=0
  if [ "${#words[@]}" -gt 0 ]; then _atlas_cmd_run "$folder" "$depth" "${words[@]}"; fi
  words=()
  return 0
}

# Inside "...": \ escapes $ ` " \ and newline; $( and ` cannot be read.
_atlas_cmd_dquote() {
  local d plain
  while [ "$i" -lt "$n" ]; do
    # Jump over plain text in one step (long commit messages).
    plain="${s:i}"
    plain="${plain%%[\"\\\`\$]*}"
    word+="$plain"
    i=$((i + ${#plain}))
    [ "$i" -lt "$n" ] || break
    d="${s:i:1}"
    case "$d" in
      '"') i=$((i + 1)); return 0 ;;
      '\')
        case "${s:i+1:1}" in
          '$' | '`' | '"' | '\') word+="${s:i+1:1}" ;;
          $'\n') ;;
          *) word+="\\${s:i+1:1}" ;;
        esac
        i=$((i + 2)) ;;
      '`') _ATLAS_UNSAFE=1; word+="$d"; i=$((i + 1)) ;;
      '$')
        if [ "${s:i+1:1}" = '(' ]; then _ATLAS_UNSAFE=1; fi
        word+="$d"; i=$((i + 1)) ;;
      *) word+="$d"; i=$((i + 1)) ;;
    esac
  done
  _ATLAS_UNSAFE=1
  return 0
}

# Inside $'...': \x stands for x (close enough to know where it ends).
_atlas_cmd_ansi() {
  local d
  while [ "$i" -lt "$n" ]; do
    d="${s:i:1}"
    case "$d" in
      "'") i=$((i + 1)); return 0 ;;
      '\') word+="${s:i+1:1}"; i=$((i + 2)) ;;
      *) word+="$d"; i=$((i + 1)) ;;
    esac
  done
  _ATLAS_UNSAFE=1
  return 0
}

# ${...}: kept as written; a substitution inside cannot be read.
_atlas_cmd_param() {
  local level=0 d
  while [ "$i" -lt "$n" ]; do
    d="${s:i:1}"
    word+="$d"; i=$((i + 1))
    case "$d" in
      '{') level=$((level + 1)) ;;
      '}') level=$((level - 1)); if [ "$level" -eq 0 ]; then inword=1; return 0; fi ;;
      '`') _ATLAS_UNSAFE=1 ;;
      '$') if [ "${s:i:1}" = '(' ]; then _ATLAS_UNSAFE=1; fi ;;
    esac
  done
  inword=1
  _ATLAS_UNSAFE=1
  return 0
}

# A redirection: < > >> >& <& <> >| <<< (and a leading fd number). Its target
# word is dropped. << (here-doc) cannot be read.
_atlas_cmd_redirect() {
  if [ "$inword" = 1 ] && [ "$quoted" = 0 ] && [[ $word =~ ^[0-9]+$ ]]; then
    word=""; inword=0
  else
    _atlas_cmd_word
  fi
  local op="${s:i:3}"
  case "$op" in
    '<<<') i=$((i + 3)) ;;
    '<<'*)
      _ATLAS_UNSAFE=1; i=$((i + 2))
      if [ "${s:i:1}" = '-' ]; then i=$((i + 1)); fi ;;
    '<('* | '>('*) i=$((i + 1)) ;;
    '>>'* | '>&'* | '<&'* | '<>'* | '>|'*) i=$((i + 2)) ;;
    *) i=$((i + 1)) ;;
  esac
  drop=1
  return 0
}

# Reads one piece: <folder> <depth> <words...>.
_atlas_cmd_run() {
  local folder="$1" depth="$2"
  shift 2
  local -a w=("$@")
  local k=0 n=$# x joined found=0
  while [ "$k" -lt "$n" ]; do
    x="${w[k]}"
    if [[ $x =~ ^[A-Za-z_][A-Za-z0-9_]*(\[[^]]*\])?\+?= ]]; then
      k=$((k + 1)); continue
    fi
    case "$x" in
      '!') k=$((k + 1)) ;;
      if | then | else | elif | fi | for | while | until | do | done | case | esac | function | select | coproc)
        _ATLAS_UNSAFE=1; k=$((k + 1)) ;;
      env)
        k=$((k + 1))
        while [ "$k" -lt "$n" ]; do
          case "${w[k]}" in
            -i | -0 | - | --ignore-environment | --null | --unset=* | -u?*) k=$((k + 1)) ;;
            -u | --unset) k=$((k + 2)) ;;
            --) k=$((k + 1)); break ;;
            -*) _ATLAS_UNSAFE=1; return 0 ;;
            *=*) k=$((k + 1)) ;;
            *) break ;;
          esac
        done ;;
      command)
        k=$((k + 1))
        while [ "$k" -lt "$n" ]; do
          case "${w[k]}" in
            -p) k=$((k + 1)) ;;
            -*[vV]*) return 0 ;;
            --) k=$((k + 1)); break ;;
            -*) _ATLAS_UNSAFE=1; return 0 ;;
            *) break ;;
          esac
        done ;;
      time)
        k=$((k + 1))
        while [ "$k" -lt "$n" ]; do
          case "${w[k]}" in
            -p) k=$((k + 1)) ;;
            --) k=$((k + 1)); break ;;
            -*) _ATLAS_UNSAFE=1; return 0 ;;
            *) break ;;
          esac
        done ;;
      nohup)
        k=$((k + 1))
        if [ "${w[k]-}" = -- ]; then k=$((k + 1)); fi ;;
      exec)
        k=$((k + 1))
        while [ "$k" -lt "$n" ]; do
          case "${w[k]}" in
            -a) k=$((k + 2)) ;;
            --) k=$((k + 1)); break ;;
            -[cl] | -cl | -lc) k=$((k + 1)) ;;
            -*) _ATLAS_UNSAFE=1; return 0 ;;
            *) break ;;
          esac
        done ;;
      nice)
        k=$((k + 1))
        while [ "$k" -lt "$n" ]; do
          case "${w[k]}" in
            -n | --adjustment) k=$((k + 2)) ;;
            -n?* | -[0-9]* | --adjustment=*) k=$((k + 1)) ;;
            --) k=$((k + 1)); break ;;
            -*) _ATLAS_UNSAFE=1; return 0 ;;
            *) break ;;
          esac
        done ;;
      *) break ;;
    esac
  done
  [ "$k" -lt "$n" ] || return 0
  x="${w[k]}"
  k=$((k + 1))
  case "$x" in
    git | */git)
      _atlas_cmd_git "$folder" "${w[@]:k}" ;;
    bash | sh | */bash | */sh)
      while [ "$k" -lt "$n" ]; do
        case "${w[k]}" in
          -o | +o | -O | +O | --rcfile | --init-file) k=$((k + 2)) ;;
          --) k=$((k + 1)); break ;;
          --*) k=$((k + 1)) ;;
          -*c*) found=1; k=$((k + 1)) ;;
          -* | +*) k=$((k + 1)) ;;
          *) break ;;
        esac
      done
      if [ "$found" = 1 ] && [ "$k" -lt "$n" ]; then
        _atlas_cmd_scan "${w[k]}" "$folder" $((depth + 1))
      else
        _atlas_cmd_hidden "${w[@]:k}"
      fi ;;
    eval)
      if [ "$k" -lt "$n" ]; then
        printf -v joined '%s ' "${w[@]:k}"
        _atlas_cmd_scan "${joined% }" "$folder" $((depth + 1))
      fi ;;
    *)
      _atlas_cmd_hidden "${w[@]:k}" ;;
  esac
  return 0
}

# An unknown command word followed by the word `git` (timeout 60 git, sudo
# git, xargs git; also inside a quoted argument, as in zsh -c "git commit")
# may run git: that cannot be read. Costs a `?` for echo "use git".
_atlas_cmd_hidden() {
  local x t
  local -a toks
  for x in "$@"; do
    read -r -d '' -a toks <<< "${x//[;&|()]/ }" || true
    for t in "${toks[@]}"; do
      case "$t" in
        git | */git) _ATLAS_UNSAFE=1; return 0 ;;
      esac
    done
  done
  return 0
}

# Reads a git call: <folder> <words after git...>. Adds a line to _ATLAS_CALLS.
_atlas_cmd_git() {
  local folder="$1"
  shift
  local -a w=("$@") cfg=() rest=() parts=()
  local k=0 n=$# x dir="" where sub val line seen=" " tries=0
  while [ "$k" -lt "$n" ]; do
    x="${w[k]}"
    case "$x" in
      -C)
        x="${w[k+1]-}"
        if [ -z "$x" ]; then :
        elif [[ $x == /* ]] || [ -z "$dir" ]; then dir="$x"
        else dir="${dir%/}/$x"
        fi
        k=$((k + 2)) ;;
      -c) cfg+=(-c "${w[k+1]-}"); k=$((k + 2)) ;;
      --git-dir | --work-tree | --namespace | --super-prefix | --config-env | --attr-source)
        k=$((k + 2)) ;;
      -*) k=$((k + 1)) ;;
      *) break ;;
    esac
  done
  [ "$k" -lt "$n" ] || return 0
  sub="${w[k]}"
  rest=("${w[@]:k+1}")
  if [[ $dir == /* ]]; then where="$dir"
  elif [ -n "$dir" ]; then where="${folder:-.}/$dir"
  else where="${folder:-.}"
  fi
  while [ "$tries" -lt 10 ] && [[ $seen != *" $sub "* ]]; do
    tries=$((tries + 1))
    seen+="$sub "
    val="$(git "${cfg[@]}" -C "$where" config --get "alias.$sub" 2>/dev/null)" || break
    if [[ $val == '!'* ]]; then _ATLAS_UNSAFE=1; return 0; fi
    read -r -a parts <<< "$val"
    [ "${#parts[@]}" -gt 0 ] || break
    sub="${parts[0]}"
    rest=("${parts[@]:1}" "${rest[@]}")
  done
  # Each field on one line: tabs and newlines inside become spaces.
  line=""
  if [ "${#rest[@]}" -gt 0 ]; then printf -v line '%s ' "${rest[@]}"; line="${line% }"; fi
  sub="${sub//[$'\t\n']/ }"
  dir="${dir//[$'\t\n']/ }"
  line="${line//[$'\t\n']/ }"
  _ATLAS_CALLS+=("$sub"$'\t'"$dir"$'\t'"$line")
  return 0
}
