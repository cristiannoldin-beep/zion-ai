#!/bin/sh

set -eu

repository_dir=$(cd "$(dirname "$0")" && pwd -P)
skills_manifest="$repository_dir/skills.txt"
claude_dirs=
codex_dirs=
pi_agent_dir=${PI_CODING_AGENT_DIR:-$HOME/.pi/agent}
tab=$(printf '\t')
newline=$(printf '\n_')
newline=${newline%_}

mode=
targets=
assume_yes=no
want_skills=no
want_agents=no
content=all

print_usage() {
  printf '%s\n' 'Uso: sh setup.sh --list [alvos...]' \
    '     sh setup.sh --install [alvos...] [--yes]' \
    '     sh setup.sh --backup [--yes]' \
    '' \
    'Conteúdo (com --list e --install; sem flag, ou com as duas, instala tudo):' \
    '  --skills     só skills, sem perfis de agentes nem instruções' \
    '  --agents     só perfis de agentes e instruções (claude-full, codex-full, pi, full, all)' \
    '' \
    'Alvos (sem alvo em --install, este uso é exibido):' \
    '  all          todos os alvos suportados' \
    '  full         Claude Code e Codex completos, agentes e instruções do Pi, com limpeza do legado' \
    '  pi           skills, instruções e perfis para a extensão em ~/.pi/agent' \
    '  claude       skills em ~/.claude/skills' \
    '  codex        skills em ~/.agents/skills' \
    '  agy          skills em ~/.gemini/antigravity/skills' \
    '  opencode     skills em ~/.config/opencode/skills' \
    '  copilot      skills em ~/.copilot/skills' \
    '  claude-full  claude + agentes e CLAUDE.md' \
    '  codex-full   codex + agentes e AGENTS.md' \
    '' \
    'Homes personalizadas (podem ser repetidas; com caminho, só as homes informadas são usadas):' \
    '  --claude=<pasta>  claude-full na pasta informada (sem caminho: $CLAUDE_CONFIG_DIR ou ~/.claude)' \
    '  --codex=<pasta>   codex-full na pasta informada (sem caminho: $CODEX_HOME ou ~/.codex)' \
    '  ex.: sh setup.sh --install --claude=~/.claude-a --codex=~/.codex-a --codex=~/.codex-b' \
    '' \
    'Opções: --claude (= claude-full), --codex (= codex-full), --pi (= pi), --force (= --install --yes), --yes, --help'
}

has_target() {
  case " $targets " in
    *" $1 "*) return 0 ;;
    *) return 1 ;;
  esac
}

add_target() {
  has_target "$1" || targets="${targets:+$targets }$1"
}

is_known_target() {
  case "$1" in
    all|full|pi|claude|codex|agy|opencode|copilot|claude-full|codex-full) return 0 ;;
    *) return 1 ;;
  esac
}

select_targets() {
  printf '%s\n' 'Alvos de instalação:' \
    '  1) all          todos os alvos: skills, agentes e instruções' \
    '  2) pi           skills, instruções e perfis do Pi' \
    '  3) full         Claude Code e Codex completos, agentes e instruções do Pi, com limpeza do legado' \
    '  4) claude       só skills do Claude Code' \
    '  5) codex        só skills do Codex' \
    '  6) agy          só skills do Antigravity' \
    '  7) opencode     só skills do OpenCode' \
    '  8) copilot      só skills do Copilot' \
    '  9) claude-full  Claude Code completo: skills, agentes e instruções' \
    '  10) codex-full  Codex completo: skills, agentes e instruções'
  printf 'Escolha os números separados por espaço: '
  read -r choice || choice=
  set -f
  for number in $choice; do
    case "$number" in
      1) add_target all ;;
      2) add_target pi ;;
      3) add_target full ;;
      4) add_target claude ;;
      5) add_target codex ;;
      6) add_target agy ;;
      7) add_target opencode ;;
      8) add_target copilot ;;
      9) add_target claude-full ;;
      10) add_target codex-full ;;
      *) set +f; printf 'Opção inválida: %s\n' "$number" >&2; targets=; return 1 ;;
    esac
  done
  set +f
  [ -n "$targets" ] || { printf '%s\n' 'Nenhum alvo selecionado.' >&2; return 1; }
}

includes_skills() {
  [ "$content" != agents ]
}

includes_agents() {
  [ "$content" != skills ]
}

resolve_content() {
  if [ "$want_skills" = yes ] && [ "$want_agents" = no ]; then content=skills
  elif [ "$want_agents" = yes ] && [ "$want_skills" = no ]; then content=agents
  else content=all
  fi
}

filter_agent_targets() {
  includes_agents || return 0
  includes_skills && return 0
  kept=
  for target in $targets; do
    case "$target" in
      claude|codex|agy|opencode|copilot)
        printf 'Aviso: o alvo %s só tem skills e foi ignorado com --agents.\n' "$target" >&2 ;;
      *) kept="${kept:+$kept }$target" ;;
    esac
  done
  targets=$kept
  [ -n "$targets" ] || {
    printf '%s\n' 'Nenhum alvo selecionado tem agentes. Nada foi alterado.' >&2
    return 1
  }
}

has_agent_target() {
  has_target all || has_target full || has_target pi || has_target claude-full || has_target codex-full
}

select_content() {
  printf '%s\n' 'Conteúdo da instalação:' \
    '  1) tudo' \
    '  2) só skills' \
    '  3) só agentes e instruções'
  printf 'Escolha o número (Enter = tudo): '
  read -r choice || { printf '\n%s\n' 'Nenhum conteúdo selecionado.' >&2; return 1; }
  case "$choice" in
    ""|1) ;;
    2) want_skills=yes ;;
    3) want_agents=yes ;;
    *) printf 'Opção inválida: %s\n' "$choice" >&2; return 1 ;;
  esac
}

pi_skills_active() {
  includes_skills && { has_target pi || has_target all; }
}

pi_agents_active() {
  includes_agents && complete_target pi
}

pi_active() {
  pi_skills_active || pi_agents_active
}

physical_dir() {
  (cd "$1" 2>/dev/null && pwd -P) || printf '%s\n' "$1"
}

normalize_agent_home() {
  agent_home=$2
  case "$agent_home" in
    *"$tab"*|*"$newline"*) printf '%s inválido (tab ou quebra de linha): %s\n' "$1" "$2" >&2; return 1 ;;
  esac
  case "$agent_home" in
    "~"|"~/"*) agent_home="$HOME${agent_home#"~"}" ;;
  esac
  while [ "$agent_home" != "${agent_home%/}" ]; do agent_home=${agent_home%/}; done
  case "$agent_home" in
    /*) ;;
    *) printf '%s inválido (use um caminho absoluto ou iniciado por ~/): %s\n' "$1" "$2" >&2; return 1 ;;
  esac
  case "$agent_home/" in
    */../*) printf '%s inválido (componente ..): %s\n' "$1" "$2" >&2; return 1 ;;
  esac
  if [ "$(physical_dir "$agent_home")" = "$(physical_dir "$HOME")" ]; then
    printf '%s inválido (é a própria pasta pessoal): %s\n' "$1" "$2" >&2
    return 1
  fi
  printf '%s\n' "$agent_home"
}

unique_by_real_path() {
  while IFS= read -r path; do
    [ -n "$path" ] || continue
    printf '%s\t%s\n' "$(physical_dir "$(dirname "$path")")/$(basename "$path")" "$path"
  done | awk -F"$tab" '!seen[$1]++ { print $2 }'
}

unique_dirs() {
  while IFS= read -r directory; do
    printf '%s\t%s\n' "$(physical_dir "$directory")" "$directory"
  done | awk -F"$tab" '!seen[$1]++ { print $2 }'
}

claude_active() {
  has_target claude || complete_target claude-full
}

codex_active() {
  has_target codex || complete_target codex-full
}

resolve_agent_homes() {
  if claude_active && [ -z "$claude_dirs" ]; then
    claude_dirs=$(normalize_agent_home CLAUDE_CONFIG_DIR "${CLAUDE_CONFIG_DIR:-$HOME/.claude}") || return 1
  fi
  if codex_active && [ -z "$codex_dirs" ]; then
    codex_dirs=$(normalize_agent_home CODEX_HOME "${CODEX_HOME:-$HOME/.codex}") || return 1
  fi
  claude_dirs=$(printf '%s\n' "$claude_dirs" | unique_dirs)
  codex_dirs=$(printf '%s\n' "$codex_dirs" | unique_dirs)
}

refuse_sudo() {
  if [ -n "${SUDO_USER:-}" ] && [ "$(id -u)" = 0 ]; then
    printf '%s\n' 'Rode o setup sem sudo: ele instala na pasta pessoal do usuário atual, que com sudo seria a do root. Nada foi alterado.' >&2
    return 1
  fi
}

complete_target() {
  has_target full || has_target all || has_target "$1"
}

skill_targets() {
  for target in $targets; do
    case "$target" in
      full) printf '%s\n' claude-full codex-full ;;
      all) printf '%s\n' pi claude-full codex-full agy opencode copilot ;;
      *) printf '%s\n' "$target" ;;
    esac
  done | awk '!seen[$0]++'
}

target_skills_dirs() {
  case "$1" in
    pi) printf '%s\n' "$pi_agent_dir/skills" ;;
    claude|claude-full) printf '%s\n' "$claude_dirs" | sed 's|$|/skills|' ;;
    codex|codex-full) printf '%s\n' "$HOME/.agents/skills" ;;
    agy) printf '%s\n' "$HOME/.gemini/antigravity/skills" ;;
    opencode) printf '%s\n' "$HOME/.config/opencode/skills" ;;
    copilot) printf '%s\n' "$HOME/.copilot/skills" ;;
  esac
}

skill_dirs() {
  for target in $(skill_targets); do target_skills_dirs "$target"; done | unique_dirs
}

removal_paths() {
  printf '%s\n' \
    "$HOME/.local/share/ai-forge" \
    "$HOME/.local/bin/forge" \
    "$HOME/.local/share/ai-docs" \
    "$HOME/.local/state/ai-docs"
  if [ -L "$HOME/.ai-docs" ]; then printf '%s\n' "$HOME/.ai-docs"; fi
}

is_preserved_skill() {
  case "$1" in
    .*|*.backup-*|ai-memory-*|herdr-board|synced|impeccable) return 0 ;;
    *) return 1 ;;
  esac
}

points_to_legacy() {
  [ -L "$1" ] || return 1
  case "$(readlink "$1")" in
    *"/.ai-docs"*|*"/ai-docs/"*|*"/ai-forge/"*|*"/forge-skills/"*) return 0 ;;
    *) return 1 ;;
  esac
}

is_managed_instructions_link() {
  [ -L "$1" ] || return 1
  [ "$(readlink "$1")" = "$repository_dir/AGENTS.md" ] || points_to_legacy "$1"
}

list_instructions() {
  includes_agents || return 0
  if complete_target pi; then printf '%s\n' "$pi_agent_dir/AGENTS.md"; fi
  if complete_target claude-full; then printf '%s\n' "$claude_dirs" | sed 's|$|/CLAUDE.md|'; fi
  if complete_target codex-full; then printf '%s\n' "$codex_dirs" | sed 's|$|/AGENTS.md|'; fi
}

list_agent_removals() {
  includes_agents || return 0
  [ -d "$1" ] || return 0
  for entry in "$1"/*; do
    [ -e "$entry" ] || [ -L "$entry" ] || continue
    [ -L "$entry" ] || continue
    case "$(readlink "$entry")" in
      "$repository_dir/agents/$2"/*) printf '%s\n' "$entry"; continue ;;
    esac
    if [ -e "$repository_dir/agents/$2/$(basename "$entry")" ]; then printf '%s\n' "$entry"; continue; fi
    if points_to_legacy "$entry"; then printf '%s\n' "$entry"; fi
  done
}

list_pi_agent_removals() {
  list_agent_removals "$pi_agent_dir/agents" pi-extension
}

list_skill_entries() {
  includes_skills || return 0
  skill_dirs | while IFS= read -r directory; do
    [ -d "$directory" ] || continue
    for entry in "$directory"/*; do
      [ -e "$entry" ] || [ -L "$entry" ] || continue
      is_preserved_skill "$(basename "$entry")" || printf '%s\n' "$entry"
    done
  done | awk '!seen[$0]++'
}

list_backups() {
  {
    list_skill_entries | while IFS= read -r entry; do
      if [ ! -L "$entry" ]; then printf '%s\n' "$entry"; fi
    done
    list_links | while IFS="$tab" read -r entry source; do
      if [ -e "$entry" ] && [ ! -L "$entry" ]; then printf '%s\n' "$entry"; fi
    done
  } | unique_by_real_path
}

list_removals() {
  if has_target full && [ "$content" = all ]; then
    removal_paths | while IFS= read -r path; do
      if [ -e "$path" ] || [ -L "$path" ]; then printf '%s\n' "$path"; fi
    done
    if points_to_legacy "$HOME/.gemini/GEMINI.md"; then printf '%s\n' "$HOME/.gemini/GEMINI.md"; fi
  fi
  list_skill_entries | while IFS= read -r entry; do
    if [ -L "$entry" ]; then printf '%s\n' "$entry"; fi
  done
  list_instructions | while IFS= read -r path; do
    if is_managed_instructions_link "$path"; then printf '%s\n' "$path"; fi
  done
  if complete_target claude-full; then
    printf '%s\n' "$claude_dirs" | while IFS= read -r directory; do list_agent_removals "$directory/agents" claude; done
  fi
  if complete_target codex-full; then
    printf '%s\n' "$codex_dirs" | while IFS= read -r directory; do list_agent_removals "$directory/agents" codex; done
  fi
  if complete_target pi; then list_pi_agent_removals; fi
}

emit_link() {
  printf '%s\t%s\n' "$1" "$2"
}

list_links() {
  if includes_skills; then
    skill_dirs | while IFS= read -r directory; do
      while IFS= read -r skill; do
        [ -n "$skill" ] || continue
        emit_link "$directory/$skill" "$repository_dir/skills/$skill"
      done < "$skills_manifest"
    done
  fi
  includes_agents || return 0
  if complete_target claude-full; then
    printf '%s\n' "$claude_dirs" | while IFS= read -r directory; do
      for agent in "$repository_dir"/agents/claude/*.md; do
        emit_link "$directory/agents/$(basename "$agent")" "$agent"
      done
    done
  fi
  if complete_target codex-full; then
    printf '%s\n' "$codex_dirs" | while IFS= read -r directory; do
      for agent in "$repository_dir"/agents/codex/*.toml; do
        emit_link "$directory/agents/$(basename "$agent")" "$agent"
      done
    done
  fi
  if complete_target pi; then
    for agent in "$repository_dir"/agents/pi-extension/*.md; do
      emit_link "$pi_agent_dir/agents/$(basename "$agent")" "$agent"
    done
  fi
}

check_skills() {
  while IFS= read -r skill; do
    [ -n "$skill" ] || continue
    [ -f "$repository_dir/skills/$skill/SKILL.md" ] || {
      printf 'Skill listada sem SKILL.md: %s\n' "$skill" >&2
      return 1
    }
  done < "$skills_manifest"
}

print_plan() {
  printf '%s\n' 'Setup zion-ai' "Checkout: $repository_dir" "Alvos: $targets"
  case "$content" in
    skills) printf '%s\n' 'Conteúdo: só skills' ;;
    agents) printf '%s\n' 'Conteúdo: só agentes e instruções' ;;
  esac
  if pi_active; then printf 'Pi: %s\n' "$pi_agent_dir"; fi
  if claude_active; then printf '%s\n' "$claude_dirs" | sed 's/^/Claude Code: /'; fi
  if codex_active; then printf '%s\n' "$codex_dirs" | sed 's/^/Codex: /'; fi
  printf '\n%s\n' 'Será removido (links e legado ai-docs/Forge, sem backup):'
  removals=$(list_removals)
  if [ -n "$removals" ]; then printf '%s\n' "$removals" | sed 's/^/  - /'; else printf '%s\n' '  (nada)'; fi
  printf '\n%s\n' 'Será movido para backup (<nome>.backup-<data>):'
  backups=$(list_backups)
  if [ -n "$backups" ]; then printf '%s\n' "$backups" | sed 's/^/  - /'; else printf '%s\n' '  (nada)'; fi
  printf '\n%s\n' 'Preservado: programas e configurações dos agentes (inclusive OpenCode), skills ai-memory-*, herdr-board, synced, impeccable, itens com ponto e *.backup-*.' 'Arquivos reais no lugar de um link novo são movidos para <arquivo>.backup-<data>.'
  printf '\n%s\n' 'Será linkado:'
  list_links | awk '!seen[$0]++' | while IFS="$tab" read -r link target; do printf '  %s -> %s\n' "$link" "$target"; done
  if includes_agents && { complete_target pi || complete_target claude-full || complete_target codex-full; }; then
    printf '\n%s\n' 'Instruções locais que receberão o bloco do Zion:'
    list_instructions | sed 's/^/  /'
    if complete_target codex-full; then
      printf '%s\n' "$codex_dirs" | while IFS= read -r directory; do
        if [ -s "$directory/AGENTS.override.md" ]; then
          printf 'Aviso: o Codex dá prioridade a %s.\n' "$directory/AGENTS.override.md"
        fi
      done
    fi
  fi
}

validate_entry() {
  case "${HOME:-}" in
    ""|/) printf 'HOME inválido, caminho recusado: %s\n' "$1" >&2; return 1 ;;
    /*) ;;
    *) printf 'HOME inválido, caminho recusado: %s\n' "$1" >&2; return 1 ;;
  esac
  case "/$1/" in
    */../*) printf 'Caminho com .. recusado: %s\n' "$1" >&2; return 1 ;;
  esac
  case "$1" in
    "$HOME"/?*) ;;
    *) printf 'Caminho fora da pasta pessoal recusado: %s\n' "$1" >&2; return 1 ;;
  esac
  real_home=$(cd "$HOME" 2>/dev/null && pwd -P) || real_home=
  real_parent=$(cd "$(dirname "$1")" 2>/dev/null && pwd -P) || real_parent=
  case "$real_home" in
    ""|/) printf 'HOME inválido, caminho recusado: %s\n' "$1" >&2; return 1 ;;
  esac
  case "$real_parent" in
    "$real_home"|"$real_home"/*) ;;
    *) printf 'Caminho fora da pasta pessoal recusado: %s\n' "$1" >&2; return 1 ;;
  esac
  if [ ! -w "$real_parent" ]; then
    printf 'Caminho recusado, sem permissão de escrita no diretório: %s\n' "$1" >&2
    return 1
  fi
}

validate_home() {
  case "${HOME:-}" in
    *"$tab"*|*"$newline"*) printf 'HOME inválido (tab ou quebra de linha): %s\n' "${HOME:-}" >&2; return 1 ;;
  esac
  case "${HOME:-}" in
    ""|/) ;;
    /*)
      case "$HOME/" in
        */../*) ;;
        *) return 0 ;;
      esac ;;
  esac
  printf 'HOME inválido (precisa ser absoluto, diferente de / e sem ..): %s\n' "${HOME:-}" >&2
  return 1
}

validate_pi_agent_dir() {
  case "$pi_agent_dir" in
    *"$tab"*|*"$newline"*) printf 'PI_CODING_AGENT_DIR inválido (tab ou quebra de linha): %s\n' "$pi_agent_dir" >&2; return 1 ;;
  esac
  case "$pi_agent_dir" in
    /*) ;;
    *) printf 'PI_CODING_AGENT_DIR inválido (precisa ser absoluto): %s\n' "$pi_agent_dir" >&2; return 1 ;;
  esac
  case "/$pi_agent_dir/" in
    */../*) printf 'PI_CODING_AGENT_DIR inválido (componente ..): %s\n' "$pi_agent_dir" >&2; return 1 ;;
  esac
  if pi_agents_active; then validate_destination "$pi_agent_dir/agents/profile.md" || return 1; fi
  if pi_skills_active; then validate_destination "$pi_agent_dir/skills/profile" || return 1; fi
}

validate_destination() {
  probe=$(dirname "$1")
  while :; do
    if [ -L "$probe" ] && [ ! -e "$probe" ]; then
      printf 'Destino com link quebrado recusado: %s\n' "$probe" >&2
      return 1
    fi
    if [ -e "$probe" ]; then
      [ -d "$probe" ] || { printf 'Destino que não é diretório recusado: %s\n' "$probe" >&2; return 1; }
      break
    fi
    next=$(dirname "$probe")
    [ "$next" != "$probe" ] || break
    probe=$next
  done
  real_home=$(cd "$HOME" 2>/dev/null && pwd -P) || real_home=
  real_probe=$(cd "$probe" 2>/dev/null && pwd -P) || real_probe=
  case "$real_home" in
    ""|/) printf 'HOME inválido, destino recusado: %s\n' "$1" >&2; return 1 ;;
  esac
  case "$real_probe" in
    "$real_home"|"$real_home"/*) return 0 ;;
  esac
  printf 'Destino fora da pasta pessoal recusado: %s\n' "$1" >&2
  return 1
}

inside_removal_path() {
  [ "$content" = all ] && has_target full || return 1
  removal_paths | {
    while IFS= read -r root; do
      physical_root=$(physical_dir "$root")
      for candidate in "$real_probe" "$(dirname "$1")"; do
        case "$candidate" in
          "$root"|"$root"/*|"$physical_root"|"$physical_root"/*) exit 0 ;;
        esac
      done
    done
    exit 1
  }
}

refuse_removal_destination() {
  if inside_removal_path "$1"; then
    printf 'Destino recusado dentro de um caminho que a limpeza do legado apagaria: %s\n' "$1" >&2
    return 1
  fi
}

validate_link_collisions() {
  collisions=$(list_links | while IFS="$tab" read -r link target; do
    printf '%s/%s\t%s\n' "$(physical_dir "$(dirname "$link")")" "$(basename "$link")" "$target"
  done | awk -F"$tab" '($1 in seen) && seen[$1] != $2 { print $1 } { seen[$1] = $2 }')
  [ -z "$collisions" ] || {
    printf 'Destinos de links colidem na mesma pasta real, recusado: %s\n' "$collisions" >&2
    return 1
  }
}

entry_real_path() {
  if [ -L "$1" ]; then
    printf '%s/%s\n' "$(physical_dir "$(dirname "$1")")" "$(basename "$1")"
  else
    physical_dir "$1"
  fi
}

validate_repository_outside() {
  printf '%s\n' "$1" | while IFS= read -r entry; do
    [ -n "$entry" ] || continue
    real_entry=$(entry_real_path "$entry")
    case "$repository_dir" in
      "$real_entry"|"$real_entry"/*)
        printf 'Checkout dentro de um caminho a ser removido ou movido para backup, recusado: %s\n' "$entry" >&2
        exit 1 ;;
    esac
  done
}

validate_link_destination() {
  validate_destination "$1" || return 1
  refuse_removal_destination "$1" || return 1
  case "$real_probe" in
    "$repository_dir"|"$repository_dir"/*)
      printf 'Destino recusado dentro do checkout: %s\n' "$1" >&2
      return 1 ;;
  esac
  if [ ! -w "$real_probe" ]; then
    printf 'Destino recusado, sem permissão de escrita no diretório: %s\n' "$real_probe" >&2
    return 1
  fi
}

validate_destinations() {
  if pi_active; then validate_pi_agent_dir || return 1; fi
  list_links | while IFS="$tab" read -r link target; do
    validate_link_destination "$link" || exit 1
  done || return 1
  validate_link_collisions || return 1
  list_instructions | while IFS= read -r path; do
    validate_instructions "$path" || exit 1
  done
}

validate_entries() {
  printf '%s\n' "$1" | while IFS= read -r path; do
    [ -z "$path" ] || validate_entry "$path" || exit 1
  done
}

remove_entry() {
  validate_entry "$1" || return 1
  if [ -L "$1" ] || [ -f "$1" ]; then rm -f "$1"; else rm -rf "$1"; fi
  printf '  apagado: %s\n' "$1"
}

backup_entry() (
  validate_entry "$1" || return 1
  backup_base="$1.backup-$(date +%Y%m%d%H%M%S)"
  backup_path=$backup_base
  suffix=1
  while [ -e "$backup_path" ] || [ -L "$backup_path" ]; do
    backup_path="$backup_base-$suffix"
    suffix=$((suffix + 1))
  done
  mv "$1" "$backup_path"
  printf '  movido para backup: %s -> %s\n' "$1" "$backup_path"
)

link_entry() {
  mkdir -p "$(dirname "$1")"
  if [ -L "$1" ]; then
    rm -f "$1"
  elif [ -e "$1" ]; then
    backup_entry "$1"
  fi
  ln -s "$2" "$1"
  printf '  linkado: %s -> %s\n' "$1" "$2"
}

confirm() {
  [ "$assume_yes" = no ] || return 0
  printf '\n%s [s/N] ' "$1"
  read -r answer || answer=
  case "$answer" in
    s|S|sim|Sim|SIM|y|Y|yes) return 0 ;;
  esac
  printf '%s\n' 'Setup cancelado. Nada foi alterado.' >&2
  return 1
}

render_instructions() {
  awk '
    BEGIN {
      begin = "<!-- zion-ai:start -->"
      end = "<!-- zion-ai:end -->"
    }
    FILENAME == ARGV[1] { rules[++count] = $0; next }
    $0 == begin {
      if (found) { invalid = 1; exit }
      found = 1
      inside = 1
      print_block()
      next
    }
    $0 == end {
      if (!inside) { invalid = 1; exit }
      inside = 0
      next
    }
    !inside { print }
    END {
      if (inside || invalid) exit 1
      if (!found) {
        if (FNR) print ""
        print_block()
      }
    }
    function print_block(   i) {
      print begin
      for (i = 1; i <= count; i++) print rules[i]
      print end
    }
  ' "$repository_dir/AGENTS.md" "$1"
}

validate_instructions() {
  validate_destination "$1" || return 1
  refuse_removal_destination "$1" || return 1
  case "$real_probe" in
    "$repository_dir"|"$repository_dir"/*)
      printf 'Instruções recusadas dentro do checkout: %s\n' "$1" >&2
      return 1 ;;
  esac
  if [ ! -w "$real_probe" ]; then
    printf 'Instruções recusadas, sem permissão de escrita no diretório: %s\n' "$real_probe" >&2
    return 1
  fi
  if is_managed_instructions_link "$1"; then return 0; fi
  if [ -L "$1" ] || { [ -e "$1" ] && [ ! -f "$1" ]; }; then
    printf 'Instruções recusadas, use um arquivo regular: %s\n' "$1" >&2
    return 1
  fi
  if [ -f "$1" ] && [ ! -w "$1" ]; then
    printf 'Instruções recusadas, sem permissão de escrita no arquivo: %s\n' "$1" >&2
    return 1
  fi
  if [ -f "$1" ] && ! render_instructions "$1" >/dev/null; then
    printf 'Instruções recusadas, bloco Zion inválido: %s\n' "$1" >&2
    return 1
  fi
}

write_instructions() (
  path=$1
  validate_instructions "$path" || return 1
  mkdir -p "$(dirname "$path")"
  temporary=$(mktemp "$path.zion.XXXXXX")
  trap 'rm -f "$temporary"' EXIT
  previous=/dev/null
  if [ -f "$path" ]; then
    previous=$path
    cp -p "$path" "$temporary"
  fi
  render_instructions "$previous" > "$temporary"
  if cmp -s "$previous" "$temporary"; then return 0; fi
  mv -f "$temporary" "$path"
  printf '  instruções atualizadas: %s\n' "$path"
)

install() {
  check_skills
  validate_destinations || return 1
  print_plan
  removals=$(list_removals)
  backups=$(list_backups)
  validate_entries "$removals" || return 1
  validate_entries "$backups" || return 1
  validate_repository_outside "$removals" || return 1
  validate_repository_outside "$backups" || return 1
  confirm 'Aplicar a instalação (remover os itens e mover os reais para backup)?' || return 1
  printf '\n%s\n' 'Limpando:'
  printf '%s\n' "$removals" | while IFS= read -r path; do
    [ -z "$path" ] || remove_entry "$path"
  done
  printf '%s\n' "$backups" | while IFS= read -r path; do
    [ -z "$path" ] || backup_entry "$path"
  done
  printf '\n%s\n' 'Linkando:'
  list_links | awk '!seen[$0]++' | while IFS="$tab" read -r link target; do link_entry "$link" "$target"; done
  list_instructions | while IFS= read -r path; do write_instructions "$path"; done
  printf '\n%s\n' 'Instalação concluída. Reinicie os agentes configurados para recarregar.'
}

main() {
  for option in "$@"; do
    case "$option" in
      --list|--install|--backup)
        [ -z "$mode" ] || { print_usage >&2; return 2; }
        mode=$option ;;
      --force)
        [ -z "$mode" ] || { print_usage >&2; return 2; }
        mode=--install
        assume_yes=yes ;;
      --skills) want_skills=yes ;;
      --agents) want_agents=yes ;;
      --claude) add_target claude-full ;;
      --codex) add_target codex-full ;;
      --claude=*)
        add_target claude-full
        directory=$(normalize_agent_home --claude "${option#*=}") || return 1
        claude_dirs="${claude_dirs:+$claude_dirs$newline}$directory" ;;
      --codex=*)
        add_target codex-full
        directory=$(normalize_agent_home --codex "${option#*=}") || return 1
        codex_dirs="${codex_dirs:+$codex_dirs$newline}$directory" ;;
      --pi) add_target pi ;;
      --yes) assume_yes=yes ;;
      --help|-h) print_usage; return 0 ;;
      -*) print_usage >&2; return 2 ;;
      *)
        is_known_target "$option" || { print_usage >&2; return 2; }
        case "$option" in
          all) add_target all ;;
          *) add_target "$option" ;;
        esac ;;
    esac
  done
  [ -z "$mode" ] || refuse_sudo || return 1
  interactive=no
  if [ "$assume_yes" = no ] && [ -t 0 ]; then interactive=yes; fi
  case "$mode" in
    --list|--install)
      if [ -z "$targets" ]; then
        if [ "$mode" = --install ] && [ "$interactive" = no ]; then print_usage; return 0; fi
        select_targets || return 1
      fi
      if [ "$mode" = --install ] && [ "$interactive" = yes ] && [ "$want_skills$want_agents" = nono ] && has_agent_target; then
        select_content || return 1
      fi
      resolve_content
      filter_agent_targets || return 1
      validate_home || return 1
      resolve_agent_homes || return 1
      if [ "$mode" = --list ]; then check_skills; print_plan; else install; fi ;;
    --backup)
      [ -z "$targets" ] || { print_usage >&2; return 2; }
      [ "$want_skills$want_agents" = nono ] || { print_usage >&2; return 2; }
      if [ "$assume_yes" = yes ]; then exec sh "$repository_dir/scripts/aidoc.sh" --backup --yes; else exec sh "$repository_dir/scripts/aidoc.sh" --backup; fi ;;
    *) print_usage >&2; return 2 ;;
  esac
}

if [ -z "${ZION_SETUP_SOURCE_ONLY:-}" ]; then main "$@"; fi
