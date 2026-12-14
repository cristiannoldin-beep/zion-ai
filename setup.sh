#!/bin/sh

set -eu

repository_dir=$(cd "$(dirname "$0")" && pwd -P)
skills_manifest="$repository_dir/skills.txt"
claude_dir="$HOME/.claude"
codex_dir="$HOME/.codex"
pi_agent_dir=${PI_CODING_AGENT_DIR:-$HOME/.pi/agent}
tab=$(printf '\t')

mode=
targets=
assume_yes=no

print_usage() {
  printf '%s\n' 'Uso: sh setup.sh --list [alvos...]' \
    '     sh setup.sh --install [alvos...] [--yes]' \
    '     sh setup.sh --backup [--yes]' \
    '' \
    'Alvos (sem alvo em --install, este uso é exibido):' \
    '  all          todos os alvos suportados' \
    '  full         Claude Code e Codex completos, com limpeza do legado' \
    '  pi           skills, instruções e perfis para a extensão em ~/.pi/agent' \
    '  claude       skills em ~/.claude/skills' \
    '  codex        skills em ~/.agents/skills' \
    '  agy          skills em ~/.gemini/antigravity/skills' \
    '  opencode     skills em ~/.config/opencode/skills' \
    '  copilot      skills em ~/.copilot/skills' \
    '  claude-full  claude + agentes e CLAUDE.md' \
    '  codex-full   codex + agentes e AGENTS.md' \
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
    '  1) all' \
    '  2) pi' \
    '  3) full' \
    '  4) claude' \
    '  5) codex' \
    '  6) agy' \
    '  7) opencode' \
    '  8) copilot' \
    '  9) claude-full' \
    '  10) codex-full'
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

target_skills_dir() {
  case "$1" in
    pi) printf '%s\n' "$pi_agent_dir/skills" ;;
    claude|claude-full) printf '%s\n' "$claude_dir/skills" ;;
    codex|codex-full) printf '%s\n' "$HOME/.agents/skills" ;;
    agy) printf '%s\n' "$HOME/.gemini/antigravity/skills" ;;
    opencode) printf '%s\n' "$HOME/.config/opencode/skills" ;;
    copilot) printf '%s\n' "$HOME/.copilot/skills" ;;
  esac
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
    .*|*.backup-*|ai-memory-*|herdr-board) return 0 ;;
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
  if complete_target pi; then printf '%s\n' "$pi_agent_dir/AGENTS.md"; fi
  if complete_target claude-full; then printf '%s\n' "$claude_dir/CLAUDE.md"; fi
  if complete_target codex-full; then printf '%s\n' "$codex_dir/AGENTS.md"; fi
}

list_agent_removals() {
  [ -d "$1" ] || return 0
  for entry in "$1"/*; do
    [ -e "$entry" ] || [ -L "$entry" ] || continue
    [ -L "$entry" ] || continue
    case "$(readlink "$entry")" in
      "$repository_dir/agents/$2"/*) printf '%s\n' "$entry"; continue ;;
    esac
    if points_to_legacy "$entry"; then printf '%s\n' "$entry"; fi
  done
}

list_pi_agent_removals() {
  list_agent_removals "$pi_agent_dir/agents" pi-extension
}

list_skill_entries() {
  for target in $(skill_targets); do
    directory=$(target_skills_dir "$target")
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
  } | awk '!seen[$0]++'
}

list_removals() {
  if has_target full; then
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
  if complete_target claude-full; then list_agent_removals "$claude_dir/agents" claude; fi
  if complete_target codex-full; then list_agent_removals "$codex_dir/agents" codex; fi
  if complete_target pi; then list_pi_agent_removals; fi
}

emit_link() {
  printf '%s\t%s\n' "$1" "$2"
}

list_links() {
  for target in $(skill_targets); do
    directory=$(target_skills_dir "$target")
    while IFS= read -r skill; do
      [ -n "$skill" ] || continue
      emit_link "$directory/$skill" "$repository_dir/skills/$skill"
    done < "$skills_manifest"
  done
  if complete_target claude-full; then
    for agent in "$repository_dir"/agents/claude/*.md; do
      emit_link "$claude_dir/agents/$(basename "$agent")" "$agent"
    done
  fi
  if complete_target codex-full; then
    for agent in "$repository_dir"/agents/codex/*.toml; do
      emit_link "$codex_dir/agents/$(basename "$agent")" "$agent"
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
  if complete_target pi; then printf 'Pi: %s\n' "$pi_agent_dir"; fi
  if has_target claude || complete_target claude-full; then printf 'Claude Code: %s\n' "$claude_dir"; fi
  if has_target codex || complete_target codex-full; then printf 'Codex: %s\n' "$codex_dir"; fi
  printf '\n%s\n' 'Será removido (links e legado ai-docs/Forge, sem backup):'
  removals=$(list_removals)
  if [ -n "$removals" ]; then printf '%s\n' "$removals" | sed 's/^/  - /'; else printf '%s\n' '  (nada)'; fi
  printf '\n%s\n' 'Será movido para backup (<nome>.backup-<data>):'
  backups=$(list_backups)
  if [ -n "$backups" ]; then printf '%s\n' "$backups" | sed 's/^/  - /'; else printf '%s\n' '  (nada)'; fi
  printf '\n%s\n' 'Preservado: programas e configurações dos agentes (inclusive OpenCode), skills ai-memory-*, herdr-board, itens com ponto e *.backup-*.' 'Arquivos reais no lugar de um link novo são movidos para <arquivo>.backup-<data>.'
  printf '\n%s\n' 'Será linkado:'
  list_links | awk '!seen[$0]++' | while IFS="$tab" read -r link target; do printf '  %s -> %s\n' "$link" "$target"; done
  if complete_target pi || complete_target claude-full || complete_target codex-full; then
    printf '\n%s\n' 'Instruções locais que receberão o bloco do Zion:'
    list_instructions | sed 's/^/  /'
    if complete_target codex-full && [ -s "$codex_dir/AGENTS.override.md" ]; then
      printf '%s\n' 'Aviso: o Codex dá prioridade a ~/.codex/AGENTS.override.md.'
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
}

validate_home() {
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
    /*) ;;
    *) printf 'PI_CODING_AGENT_DIR inválido (precisa ser absoluto): %s\n' "$pi_agent_dir" >&2; return 1 ;;
  esac
  case "/$pi_agent_dir/" in
    */../*) printf 'PI_CODING_AGENT_DIR inválido (componente ..): %s\n' "$pi_agent_dir" >&2; return 1 ;;
  esac
  validate_destination "$pi_agent_dir/agents/profile.md"
}

validate_destination() {
  probe=$(dirname "$1")
  while [ ! -d "$probe" ]; do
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

validate_destinations() {
  if complete_target pi; then validate_pi_agent_dir || return 1; fi
  list_links | while IFS="$tab" read -r link target; do
    validate_destination "$link" || exit 1
  done || return 1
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
  validate_home || return 1
  check_skills
  validate_destinations || return 1
  print_plan
  removals=$(list_removals)
  backups=$(list_backups)
  validate_entries "$removals" || return 1
  validate_entries "$backups" || return 1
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
      --claude) add_target claude-full ;;
      --codex) add_target codex-full ;;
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
  case "$mode" in
    --list|--install)
      if [ -z "$targets" ]; then
        if [ "$mode" = --install ]; then print_usage; return 0; fi
        select_targets || return 1
      fi
      if [ "$mode" = --list ]; then validate_home || return 1; check_skills; print_plan; else install; fi ;;
    --backup)
      [ -z "$targets" ] || { print_usage >&2; return 2; }
      if [ "$assume_yes" = yes ]; then exec sh "$repository_dir/scripts/aidoc.sh" --backup --yes; else exec sh "$repository_dir/scripts/aidoc.sh" --backup; fi ;;
    *) print_usage >&2; return 2 ;;
  esac
}

if [ -z "${ZION_SETUP_SOURCE_ONLY:-}" ]; then main "$@"; fi
