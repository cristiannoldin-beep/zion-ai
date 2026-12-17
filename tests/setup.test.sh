#!/bin/sh

set -eu

repo=$(cd "$(dirname "$0")/.." && pwd -P)
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
trap 'exit 130' INT TERM
GIT_CONFIG_GLOBAL=/dev/null
GIT_CONFIG_NOSYSTEM=1
ZION_SETUP_TEST=1
export GIT_CONFIG_GLOBAL GIT_CONFIG_NOSYSTEM ZION_SETUP_TEST

real_path=$PATH
failures=0
checks=0
case_number=0
status=0
output=

pass() {
  checks=$((checks + 1))
}

fail() {
  checks=$((checks + 1))
  failures=$((failures + 1))
  printf 'FALHA [%s]: %s\n' "$current" "$1"
}

assert_status() {
  if [ "$status" -eq "$1" ]; then pass; else fail "status esperado $1, obtido $status"; fi
}

assert_contains() {
  if printf '%s\n' "$output" | grep -Fq -- "$1"; then pass; else fail "saída sem: $1"; fi
}

assert_not_contains() {
  if printf '%s\n' "$output" | grep -Fq -- "$1"; then fail "saída com: $1"; else pass; fi
}

assert_link() {
  if [ -L "$1" ] && [ "$(readlink "$1")" = "$2" ]; then pass; else fail "link $1 não aponta para $2"; fi
}

assert_exists() {
  if [ -e "$1" ] || [ -L "$1" ]; then pass; else fail "ausente: $1"; fi
}

assert_absent() {
  if [ -e "$1" ] || [ -L "$1" ]; then fail "presente: $1"; else pass; fi
}

assert_file_contains() {
  if [ -f "$1" ] && grep -Fq -- "$2" "$1"; then pass; else fail "$1 sem: $2"; fi
}

assert_file_lacks() {
  if [ ! -f "$1" ]; then fail "arquivo ausente: $1"; elif grep -Fq -- "$2" "$1"; then fail "$1 com: $2"; else pass; fi
}

assert_failure() {
  if [ "$status" -ne 0 ]; then pass; else fail 'status esperado diferente de 0'; fi
}

assert_untouched() {
  assert_exists "$1/foreign-skill"
  assert_no_skills_in "$1"
}

other_skill_dirs() {
  for candidate in .pi/agent/skills .claude/skills .agents/skills .gemini/antigravity/skills .config/opencode/skills .copilot/skills; do
    [ "$candidate" = "$1" ] || printf '%s\n' "$candidate"
  done
}

make_fake_repo() {
  directory=$1
  shift
  mkdir -p "$directory"
  for sub in "$@"; do
    mkdir -p "$directory/$sub"
    printf '%s\n' "$sub" > "$directory/$sub/SKILL.md"
  done
  if [ "$#" -eq 0 ]; then printf 'x\n' > "$directory/file"; fi
  git -C "$directory" init --quiet
  git -C "$directory" add -A
  git -C "$directory" -c user.name=t -c user.email=t@t commit --quiet -m init
}

make_path_dirs() {
  basic="$root/basic"
  mkdir -p "$basic"
  for tool in sh git ls ln mv rm mkdir date readlink basename dirname sed awk cat grep sort uname env head tr id cp cmp chmod mktemp find expr script; do
    found=$(command -v "$tool" 2>/dev/null || true)
    case "$found" in
      /*) ln -sf "$found" "$basic/$tool" ;;
    esac
  done
}

new_case() {
  current=$1
  case_number=$((case_number + 1))
  home="$root/case-$case_number/home"
  mkdir -p "$home"
  HOME=$home
  unset PI_CODING_AGENT_DIR CLAUDE_CONFIG_DIR CODEX_HOME SUDO_USER
  CALLS="$root/case-$case_number/calls"
  : > "$CALLS"
  PATH="$basic"
  export HOME CALLS PATH
  share="$home/.local/share/zion"
}

without_tools() {
  PATH="$basic"
  export PATH
}

run() {
  status=0
  output=$(sh "$repo/setup.sh" "$@" 2>&1 < "$stdin_file") || status=$?
}

run_tty() {
  status=0
  output=$(script -qec "sh '$repo/setup.sh' $*" /dev/null 2>&1 < "$stdin_file") || status=$?
}

feed() {
  stdin_file="$root/stdin"
  printf '%s' "$1" > "$stdin_file"
}

skill_names() {
  grep -v '^$' "$repo/skills.txt"
}

assert_skills_in() {
  while IFS= read -r skill; do
    assert_link "$1/$skill" "$repo/skills/$skill"
  done < "$repo/skills.txt"
}

assert_no_skills_in() {
  first=$(skill_names | head -n 1)
  assert_absent "$1/$first"
}

seed_foreign() {
  mkdir -p "$1"
  mkdir -p "$1/foreign-skill" "$1/ai-memory-save" "$1/.system"
  printf 'x\n' > "$1/herdr-board"
}

assert_preserved() {
  assert_exists "$1/ai-memory-save"
  assert_exists "$1/herdr-board"
  assert_exists "$1/.system"
  assert_absent "$1/foreign-skill"
}

make_path_dirs
feed ''

new_case 'help'
run --help
assert_status 0
assert_contains 'Uso: sh setup.sh --list'
assert_contains 'claude-full'
assert_contains '--codex'
assert_contains '--pi'

new_case 'opcao desconhecida'
run --bogus
assert_status 2
assert_contains 'Uso:'

new_case 'alvo desconhecido'
run --list bogus
assert_status 2
assert_contains 'Uso:'

new_case 'modo duplicado'
run --list --install full
assert_status 2

new_case 'sem modo'
run full
assert_status 2

new_case 'list full'
run --list full
assert_status 0
assert_contains 'Alvos: full'
assert_contains "$home/.claude/skills/zion-coding-standards -> $repo/skills/zion-coding-standards"
assert_contains "$home/.agents/skills/zion-coding-standards -> $repo/skills/zion-coding-standards"
assert_contains "$home/.claude/CLAUDE.md"
assert_contains "$home/.codex/AGENTS.md"
assert_contains "$home/.codex/agents/zion-coder.toml -> $repo/agents/codex/zion-coder.toml"
assert_absent "$home/.claude"
assert_absent "$home/.codex"
assert_absent "$share"

new_case 'list all'
run --list all
assert_status 0
assert_contains 'Alvos: all'
assert_contains "$home/.pi/agent/skills/zion-coding-standards"
assert_contains "$home/.claude/CLAUDE.md"
assert_contains "$home/.codex/AGENTS.md"

new_case 'list claude'
run --list claude
assert_status 0
assert_contains "$HOME/.claude/skills/zion-coding-standards -> $repo/skills/zion-coding-standards"
assert_not_contains 'CLAUDE.md'

new_case 'list codex agy opencode copilot'
run --list codex agy opencode copilot codex
assert_status 0
assert_contains "$HOME/.agents/skills/zion-coding-standards -> $repo/skills/zion-coding-standards"
assert_contains "$HOME/.gemini/antigravity/skills/zion-coding-standards -> $repo/skills/zion-coding-standards"
assert_contains "$HOME/.config/opencode/skills/zion-coding-standards -> $repo/skills/zion-coding-standards"
assert_contains "$HOME/.copilot/skills/zion-coding-standards -> $repo/skills/zion-coding-standards"
count=$(printf '%s\n' "$output" | grep -c "^  $HOME/.agents/skills/zion-coding-standards ->" || true)
if [ "$count" -eq 1 ]; then pass; else fail "duplicado listado $count vezes"; fi

new_case 'list pi'
run --list pi
assert_status 0
assert_contains "$home/.pi/agent/skills/zion-coding-standards -> $repo/skills/zion-coding-standards"
assert_contains "$home/.pi/agent/AGENTS.md"
assert_contains "$home/.pi/agent/agents/zion-coder.md -> $repo/agents/pi-extension/zion-coder.md"

new_case 'list combinacao claude e claude-full'
run --list claude claude-full
assert_status 0
assert_contains "$home/.claude/CLAUDE.md"
count=$(printf '%s\n' "$output" | grep -c "^  $HOME/.claude/skills/zion-coding-standards ->" || true)
if [ "$count" -eq 1 ]; then pass; else fail "link compartilhado listado $count vezes"; fi

new_case 'list lista remocoes'
seed_foreign "$home/.agents/skills"
mkdir -p "$home/.local/share/ai-docs" "$home/.local/share/ai-forge" "$home/.local/bin" "$home/.local/state/ai-docs"
: > "$home/.local/bin/forge"
ln -s "$home/.local/share/ai-docs" "$home/.ai-docs"
mkdir -p "$home/.claude/agents" "$home/.codex" "$home/.gemini"
ln -s "$repo/agents/claude/zion-coder.md" "$home/.claude/agents/zion-coder.md"
ln -s "$home/.local/share/ai-docs/x" "$home/.claude/agents/old.md"
: > "$home/.claude/agents/mine.md"
ln -s "$home/.local/share/ai-docs/AGENTS.md" "$home/.codex/AGENTS.md"
ln -s "$home/.local/share/ai-docs/GEMINI.md" "$home/.gemini/GEMINI.md"
ln -s "$repo/AGENTS.md" "$home/.claude/CLAUDE.md"
run --list full
assert_status 0
assert_contains "  - $home/.local/share/ai-docs"
assert_contains "  - $home/.ai-docs"
assert_contains "  - $home/.agents/skills/foreign-skill"
assert_contains "  - $home/.claude/agents/zion-coder.md"
assert_contains "  - $home/.claude/agents/old.md"
assert_not_contains "mine.md"
assert_contains "  - $home/.codex/AGENTS.md"
assert_contains "  - $home/.gemini/GEMINI.md"
assert_contains "  - $home/.claude/CLAUDE.md"
assert_not_contains "ai-memory-save"
assert_not_contains "  - $home/.agents/skills/herdr-board"
assert_not_contains ".system"
assert_exists "$home/.agents/skills/foreign-skill"

new_case 'list nada a apagar'
run --list claude
assert_contains '(nada)'

new_case 'list so apaga alvos escolhidos'
seed_foreign "$home/.agents/skills"
seed_foreign "$home/.claude/skills"
run --list codex
assert_contains "  - $home/.agents/skills/foreign-skill"
assert_not_contains "$home/.claude/skills/foreign-skill"

new_case 'list claude-full agentes'
mkdir -p "$home/.claude/agents"
ln -s "$repo/agents/claude/zion-coder.md" "$home/.claude/agents/zion-coder.md"
: > "$home/.claude/agents/other.md"
run --list claude-full
assert_contains "  - $home/.claude/agents/zion-coder.md"
assert_not_contains "other.md"
run --list claude
assert_not_contains "zion-coder.md"

new_case 'list claude apelido'
run --list --claude
assert_status 0
assert_contains 'Alvos: claude-full'

new_case 'list skill sem SKILL.md'
fake_repo="$root/bad-repo"
rm -rf "$fake_repo"
mkdir -p "$fake_repo/skills" "$fake_repo/scripts"
cp "$repo/setup.sh" "$fake_repo/setup.sh"
printf 'ghost\n\n' > "$fake_repo/skills.txt"
status=0
output=$(sh "$fake_repo/setup.sh" --list claude 2>&1 < "$stdin_file") || status=$?
assert_status 1
assert_contains 'Skill listada sem SKILL.md: ghost'

new_case 'menu valido'
feed '3 4
'
run --list
assert_status 0
assert_contains '9) claude-full'
assert_contains 'Alvos: full claude'

new_case 'menu valido todos'
feed '3 4 5 6 7 8 9 10 10
'
run --list
assert_status 0
assert_contains 'Alvos: full claude codex agy opencode copilot claude-full codex-full'

new_case 'menu vazio'
run --install --yes
assert_status 0
assert_contains 'Uso: sh setup.sh --list'
assert_absent "$home/.codex"
assert_absent "$share"

new_case 'menu sem entrada'
feed ''
run --list
assert_status 1
assert_contains 'Nenhum alvo selecionado.'

new_case 'menu invalido'
feed '1 99
'
run --list
assert_status 1
assert_contains 'Opção inválida: 99'
assert_absent "$home/.codex"
assert_absent "$share"

new_case 'menu glob'
feed '*
'
run --list
assert_status 1
assert_contains 'Opção inválida'

new_case 'flags explicitas claude e codex'
run --install --claude --codex --yes
assert_status 0
assert_file_contains "$home/.claude/CLAUDE.md" '# Zion AI'
assert_file_contains "$home/.codex/AGENTS.md" '# Zion AI'
assert_link "$home/.codex/agents/zion-coder.toml" "$repo/agents/codex/zion-coder.toml"
assert_file_lacks "$CALLS" 'rtk '

new_case 'flag explicita pi'
run --install --pi --yes
assert_status 0
assert_skills_in "$home/.pi/agent/skills"
assert_file_contains "$home/.pi/agent/AGENTS.md" '# Zion AI'
for agent in "$repo"/agents/pi-extension/*.md; do
  assert_link "$home/.pi/agent/agents/$(basename "$agent")" "$agent"
done
assert_absent "$home/.claude"
assert_absent "$home/.codex"

new_case 'pi respeita PI_CODING_AGENT_DIR e preserva conteudo pessoal'
pi_dir="$home/.config/pi-agent"
mkdir -p "$pi_dir"
printf 'Minha regra pessoal\n<!-- ai-memory:start -->\nMemória pessoal\n<!-- ai-memory:end -->\n' > "$pi_dir/AGENTS.md"
PI_CODING_AGENT_DIR="$pi_dir"; export PI_CODING_AGENT_DIR
run --install pi --yes
assert_status 0
assert_skills_in "$pi_dir/skills"
assert_file_contains "$pi_dir/AGENTS.md" 'Minha regra pessoal'
assert_file_contains "$pi_dir/AGENTS.md" 'Memória pessoal'
assert_file_contains "$pi_dir/AGENTS.md" '# Zion AI'
assert_link "$pi_dir/agents/zion-scout.md" "$repo/agents/pi-extension/zion-scout.md"
unset PI_CODING_AGENT_DIR

new_case 'PI_CODING_AGENT_DIR fora do home recusado'
PI_CODING_AGENT_DIR="$root/outside/pi-agent"; export PI_CODING_AGENT_DIR
run --install pi --yes
assert_failure
assert_contains 'Destino fora da pasta pessoal recusado'
assert_absent "$root/outside"
unset PI_CODING_AGENT_DIR

new_case 'install all em todas as superficies'
run --install all --yes
assert_status 0
assert_skills_in "$home/.pi/agent/skills"
assert_skills_in "$home/.claude/skills"
assert_skills_in "$home/.agents/skills"
assert_skills_in "$home/.gemini/antigravity/skills"
assert_skills_in "$home/.config/opencode/skills"
assert_skills_in "$home/.copilot/skills"
assert_file_contains "$home/.claude/CLAUDE.md" '# Zion AI'
assert_file_contains "$home/.codex/AGENTS.md" '# Zion AI'
assert_file_contains "$home/.pi/agent/AGENTS.md" '# Zion AI'
assert_link "$home/.pi/agent/agents/zion-reviewer.md" "$repo/agents/pi-extension/zion-reviewer.md"
assert_link "$home/.codex/agents/zion-coder.toml" "$repo/agents/codex/zion-coder.toml"

new_case 'confirmacao negada'
seed_foreign "$home/.agents/skills"
feed 'n
'
run --install codex
assert_status 1
assert_contains 'Setup cancelado. Nada foi alterado.'
assert_exists "$home/.agents/skills/foreign-skill"
assert_no_skills_in "$home/.agents/skills"
assert_absent "$share"

new_case 'confirmacao vazia'
feed ''
run --install full
assert_status 1
assert_absent "$home/.claude/skills"

new_case 'confirmacao afirmativa'
feed 'sim
'
run --install claude
assert_status 0
assert_skills_in "$home/.claude/skills"

for pair in 'codex|.agents/skills' 'agy|.gemini/antigravity/skills' 'opencode|.config/opencode/skills' 'copilot|.copilot/skills' 'claude|.claude/skills'; do
  target=${pair%%|*}
  dest=${pair#*|}
  new_case "install $target"
  seed_foreign "$home/$dest"
  feed ''
  for other in $(other_skill_dirs "$dest"); do seed_foreign "$home/$other"; done
  run --install "$target" --yes
  assert_status 0
  for other in $(other_skill_dirs "$dest"); do assert_untouched "$home/$other"; done
  assert_skills_in "$home/$dest"
  assert_preserved "$home/$dest"
  assert_absent "$home/.claude/agents"
  assert_absent "$home/.claude/CLAUDE.md"
  assert_file_lacks "$CALLS" 'rtk '
  assert_contains 'Instalação concluída'
done

new_case 'install full migra legado e instala ambos'
seed_foreign "$home/.agents/skills"
mkdir -p "$home/.claude/agents" "$home/.local/share/ai-docs" "$home/.local/share/ai-forge" "$home/.local/state/ai-docs" "$home/.local/bin"
ln -s "$repo/agents/claude/zion-old.md" "$home/.claude/agents/zion-old.md"
: > "$home/.local/bin/forge"
ln -s "$home/.local/share/ai-docs" "$home/.ai-docs"
mkdir -p "$home/.codex" "$home/.gemini"
ln -s "$home/.local/share/ai-docs/a" "$home/.codex/AGENTS.md"
ln -s "$home/.local/share/ai-docs/g" "$home/.gemini/GEMINI.md"
ln -s "$repo/AGENTS.md" "$home/.claude/CLAUDE.md"
cp "$repo/AGENTS.md" "$root/canonical"
run --install full --yes
assert_status 0
assert_skills_in "$home/.claude/skills"
assert_skills_in "$home/.agents/skills"
assert_file_contains "$home/.claude/CLAUDE.md" '# Zion AI'
assert_file_contains "$home/.codex/AGENTS.md" '# Zion AI'
for agent in "$repo"/agents/codex/*.toml; do
  assert_link "$home/.codex/agents/$(basename "$agent")" "$agent"
done
assert_absent "$home/.claude/agents/zion-old.md"
assert_preserved "$home/.agents/skills"
assert_absent "$home/.local/share/ai-docs"
assert_absent "$home/.local/share/ai-forge"
assert_absent "$home/.local/state/ai-docs"
assert_absent "$home/.local/bin/forge"
assert_absent "$home/.ai-docs"
assert_absent "$home/.gemini/GEMINI.md"
assert_file_lacks "$CALLS" 'rtk '
assert_file_lacks "$home/.claude/CLAUDE.md" '@RTK.md'
assert_file_lacks "$home/.codex/AGENTS.md" 'RTK.md'
if cmp -s "$repo/AGENTS.md" "$root/canonical"; then pass; else fail 'instalador alterou o checkout'; fi

new_case 'install full preserva agentes Claude locais'
mkdir -p "$home/.claude/agents" "$root/fixed-date"
printf '#!/bin/sh\nprintf "%%s\\n" 20000101000000\n' > "$root/fixed-date/date"
chmod +x "$root/fixed-date/date"
PATH="$root/fixed-date:$PATH"
export PATH
printf 'Agente pessoal\n' > "$home/.claude/agents/zion-personal.md"
printf 'Coder local v1\n' > "$home/.claude/agents/zion-coder.md"
for version in 2 3 4; do
  run --install full --yes
  assert_status 0
  assert_link "$home/.claude/agents/zion-coder.md" "$repo/agents/claude/zion-coder.md"
  rm "$home/.claude/agents/zion-coder.md"
  printf 'Coder local v%s\n' "$version" > "$home/.claude/agents/zion-coder.md"
done
assert_file_contains "$home/.claude/agents/zion-personal.md" 'Agente pessoal'
assert_file_contains "$home/.claude/agents/zion-coder.md.backup-20000101000000" 'Coder local v1'
assert_file_contains "$home/.claude/agents/zion-coder.md.backup-20000101000000-1" 'Coder local v2'
assert_file_contains "$home/.claude/agents/zion-coder.md.backup-20000101000000-2" 'Coder local v3'

new_case 'install full sem rtk'
without_tools
run --install full --yes
assert_status 0
assert_contains 'Instalação concluída'
assert_file_contains "$home/.claude/CLAUDE.md" '# Zion AI'
assert_file_contains "$home/.codex/AGENTS.md" '# Zion AI'
assert_file_lacks "$CALLS" 'rtk '

new_case 'install claude-full'
seed_foreign "$home/.claude/skills"
mkdir -p "$home/.claude/agents"
ln -s "$repo/agents/claude/zion-old.md" "$home/.claude/agents/zion-old.md"
: > "$home/.claude/agents/mine.md"
run --install claude-full --yes
assert_status 0
assert_skills_in "$home/.claude/skills"
assert_file_contains "$home/.claude/CLAUDE.md" '# Zion AI'
for agent in "$repo"/agents/claude/*.md; do
  assert_link "$home/.claude/agents/$(basename "$agent")" "$agent"
done
assert_absent "$home/.claude/agents/zion-old.md"
assert_exists "$home/.claude/agents/mine.md"
assert_preserved "$home/.claude/skills"
assert_absent "$home/.codex"

new_case 'install claude e claude-full juntos'
run --install claude claude-full --yes
assert_status 0
assert_skills_in "$home/.claude/skills"
assert_file_contains "$home/.claude/CLAUDE.md" '# Zion AI'

new_case 'install --claude apelido'
run --install --claude --yes
assert_status 0
assert_file_contains "$home/.claude/CLAUDE.md" '# Zion AI'
assert_file_lacks "$CALLS" '--codex'
assert_absent "$home/.codex"
assert_absent "$home/.agents"

new_case 'install codex-full preserva instrucoes e agentes'
seed_foreign "$home/.agents/skills"
mkdir -p "$home/.codex/agents"
printf 'Regras pessoais
<!-- ai-memory:start -->
Memória pessoal
<!-- ai-memory:end -->
' > "$home/.codex/AGENTS.md"
: > "$home/.codex/agents/mine.toml"
run --install codex codex-full --yes
assert_status 0
assert_preserved "$home/.agents/skills"
assert_exists "$home/.codex/agents/mine.toml"
assert_link "$home/.codex/agents/zion-scout.toml" "$repo/agents/codex/zion-scout.toml"
assert_file_contains "$home/.codex/AGENTS.md" 'Regras pessoais'
assert_file_contains "$home/.codex/AGENTS.md" 'Memória pessoal'
assert_file_lacks "$CALLS" 'rtk '
assert_absent "$home/.claude"
printf 'Adição após setup
' >> "$home/.codex/AGENTS.md"
run --install codex-full --yes
assert_status 0
assert_file_contains "$home/.codex/AGENTS.md" 'Adição após setup'
assert_file_contains "$home/.codex/AGENTS.md" 'Memória pessoal'
count=$(grep -c '^# Zion AI$' "$home/.codex/AGENTS.md")
if [ "$count" -eq 1 ]; then pass; else fail "bloco duplicado $count vezes"; fi

new_case 'install --force'
run --force codex
assert_status 0
assert_skills_in "$home/.agents/skills"

new_case 'install multiplos alvos'
run --install codex agy codex --yes
assert_status 0
assert_skills_in "$home/.agents/skills"
assert_skills_in "$home/.gemini/antigravity/skills"
assert_absent "$home/.copilot"

new_case 'opencode nao apagado'
mkdir -p "$home/.opencode" "$home/.config/opencode" "$home/.local/share/opencode" "$home/.local/state/opencode" "$home/.cache/opencode"
printf 'keep\n' > "$home/.config/opencode/opencode.json"
run --install full opencode --yes
assert_status 0
assert_exists "$home/.opencode"
assert_exists "$home/.local/share/opencode"
assert_exists "$home/.local/state/opencode"
assert_exists "$home/.cache/opencode"
assert_file_contains "$home/.config/opencode/opencode.json" keep
assert_skills_in "$home/.config/opencode/skills"

new_case 'instrucoes Claude preservadas'
mkdir -p "$home/.claude"
printf 'Instruções pessoais
' > "$home/.claude/CLAUDE.md"
run --install claude-full --yes
assert_status 0
assert_file_contains "$home/.claude/CLAUDE.md" 'Instruções pessoais'
assert_file_contains "$home/.claude/CLAUDE.md" '# Zion AI'

new_case 'link personalizado de instrucoes e recusado'
mkdir -p "$home/.codex" "$home/.local/share/ai-docs"
printf 'Instruções pessoais
' > "$root/instructions"
ln -s "$root/instructions" "$home/.codex/AGENTS.md"
run --install full --yes
assert_status 1
assert_contains 'Instruções recusadas'
assert_link "$home/.codex/AGENTS.md" "$root/instructions"
assert_file_contains "$root/instructions" 'Instruções pessoais'
assert_exists "$home/.local/share/ai-docs"
assert_absent "$share"

new_case 'bloco incompleto de instrucoes aborta sem limpar'
mkdir -p "$home/.codex" "$home/.local/share/ai-docs"
printf 'Meu texto\n<!-- zion-ai:start -->\nRascunho parcial\n' > "$home/.codex/AGENTS.md"
run --install full --yes
assert_status 1
assert_contains 'bloco Zion inválido'
assert_file_contains "$home/.codex/AGENTS.md" 'Rascunho parcial'
assert_exists "$home/.local/share/ai-docs"
assert_absent "$share"

new_case 'instrucoes sem permissao de escrita abortam sem limpar'
mkdir -p "$home/.codex" "$home/.local/share/ai-docs"
printf 'Instruções protegidas\n' > "$home/.codex/AGENTS.md"
chmod 444 "$home/.codex/AGENTS.md"
if [ ! -w "$home/.codex/AGENTS.md" ]; then
  run --install full --yes
  assert_status 1
  assert_contains 'sem permissão de escrita no arquivo'
  assert_file_contains "$home/.codex/AGENTS.md" 'Instruções protegidas'
  assert_exists "$home/.local/share/ai-docs"
  assert_absent "$share"
  assert_absent "$home/.claude"
fi

new_case 'codex informa override e preserva arquivo'
mkdir -p "$home/.codex"
printf 'Prioridade local\n' > "$home/.codex/AGENTS.override.md"
run --install codex-full --yes
assert_status 0
assert_contains "o Codex dá prioridade a $home/.codex/AGENTS.override.md"
assert_file_contains "$home/.codex/AGENTS.override.md" 'Prioridade local'
assert_file_contains "$home/.codex/AGENTS.md" '# Zion AI'

new_case 'reinstalacao nao duplica conteudo'
run --install codex --yes
assert_status 0
run --install codex --yes
assert_status 0
assert_skills_in "$home/.agents/skills"

new_case 'remove_entry recusa fora do home'
status=0
output=$(cd "$repo" && ZION_SETUP_SOURCE_ONLY=1 sh -c '. ./setup.sh; remove_entry /etc/zion-x' 2>&1) || status=$?
assert_status 1
assert_contains 'Caminho fora da pasta pessoal recusado'
status=0
output=$(cd "$repo" && ZION_SETUP_SOURCE_ONLY=1 sh -c '. ./setup.sh; remove_entry "$HOME"' 2>&1) || status=$?
assert_status 1

new_case 'remove_entry apaga dentro do home'
mkdir -p "$home/dir/sub"
: > "$home/file"
status=0
output=$(cd "$repo" && ZION_SETUP_SOURCE_ONLY=1 sh -c '. ./setup.sh; remove_entry "$HOME/dir"; remove_entry "$HOME/file"' 2>&1) || status=$?
assert_status 0
assert_absent "$home/dir"
assert_absent "$home/file"

new_case 'remove_entry recusa HOME vazio'
: > "$root/case-$case_number/victim"
status=0
output=$(cd "$repo" && HOME='' ZION_SETUP_SOURCE_ONLY=1 sh -c ". ./setup.sh; remove_entry \"$root/case-$case_number/victim\"" 2>&1) || status=$?
assert_status 1
assert_exists "$root/case-$case_number/victim"
status=0
output=$(cd "$repo" && HOME=/ ZION_SETUP_SOURCE_ONLY=1 sh -c ". ./setup.sh; remove_entry \"$root/case-$case_number/victim\"" 2>&1) || status=$?
assert_status 1
assert_exists "$root/case-$case_number/victim"
status=0
output=$(cd "$repo" && HOME=relative ZION_SETUP_SOURCE_ONLY=1 sh -c ". ./setup.sh; remove_entry relative/x" 2>&1) || status=$?
assert_status 1

new_case 'remove_entry recusa componente ..'
: > "$root/case-$case_number/victim"
mkdir -p "$home/a"
status=0
output=$(cd "$repo" && ZION_SETUP_SOURCE_ONLY=1 sh -c '. ./setup.sh; remove_entry "$HOME/a/../../victim"' 2>&1) || status=$?
assert_status 1
assert_contains '..'
assert_exists "$root/case-$case_number/victim"

new_case 'remove_entry recusa pai real fora do home'
mkdir -p "$root/case-$case_number/outside"
: > "$root/case-$case_number/outside/victim"
ln -s "$root/case-$case_number/outside" "$home/link"
status=0
output=$(cd "$repo" && ZION_SETUP_SOURCE_ONLY=1 sh -c '. ./setup.sh; remove_entry "$HOME/link/victim"' 2>&1) || status=$?
assert_status 1
assert_exists "$root/case-$case_number/outside/victim"

new_case 'skills symlink para fora do home'
outside="$root/case-$case_number/outside"
seed_foreign "$outside"
ln -s "$outside/foreign-skill" "$outside/linked"
mkdir -p "$home/.agents"
ln -s "$outside" "$home/.agents/skills"
run --install codex --yes
assert_status 1
assert_contains 'recusado'
assert_exists "$outside/foreign-skill"
assert_exists "$outside/linked"
assert_exists "$outside/ai-memory-save"
assert_no_skills_in "$outside"
assert_absent "$share"

new_case 'prevalidacao aborta sem apagar'
outside="$root/case-$case_number/outside"
seed_foreign "$outside"
mkdir -p "$home/.local/share/ai-docs" "$home/.claude"
ln -s "$outside" "$home/.claude/skills"
run --install full --yes
assert_status 1
assert_contains 'recusado'
assert_exists "$home/.local/share/ai-docs"
assert_exists "$outside/foreign-skill"
assert_absent "$share"

new_case 'skills reais vao para backup'
mkdir -p "$home/.agents/skills/foreign-skill" "$home/.agents/skills/zion-custom" "$home/.agents/skills/old.backup-1" "$home/.agents/skills/ai-memory-x"
printf 'dados\n' > "$home/.agents/skills/foreign-skill/f"
printf 'x\n' > "$home/.agents/skills/loose-file"
ln -s "$home/elsewhere" "$home/.agents/skills/some-link"
run --list codex
assert_contains 'Será removido (links'
assert_contains 'Será movido para backup'
assert_contains "  - $home/.agents/skills/some-link"
run --install codex --yes
assert_status 0
assert_absent "$home/.agents/skills/foreign-skill"
assert_absent "$home/.agents/skills/zion-custom"
assert_absent "$home/.agents/skills/loose-file"
assert_absent "$home/.agents/skills/some-link"
assert_exists "$home/.agents/skills/old.backup-1"
assert_exists "$home/.agents/skills/ai-memory-x"
backup=$(ls "$home/.agents/skills" | grep '^foreign-skill.backup-' | head -n 1 || true)
if [ -n "$backup" ]; then pass; else fail 'backup de skill não criado'; fi
assert_file_contains "$home/.agents/skills/$backup/f" dados
for stem in zion-custom loose-file; do
  backup=$(ls "$home/.agents/skills" | grep "^$stem.backup-" | head -n 1 || true)
  if [ -n "$backup" ]; then pass; else fail "backup de $stem não criado"; fi
done
run --install codex --yes
assert_status 0
count=$(ls "$home/.agents/skills" | grep -c '^foreign-skill.backup-' || true)
if [ "$count" -eq 1 ]; then pass; else fail "backup duplicado: $count"; fi

new_case 'force combinado com outros modos'
seed_foreign "$home/.agents/skills"
run --list codex --force
assert_status 2
assert_contains 'Uso:'
run --force --list codex
assert_status 2
run --backup --force
assert_status 2
run --install codex --force
assert_status 2
assert_exists "$home/.agents/skills/foreign-skill"
assert_no_skills_in "$home/.agents/skills"
assert_absent "$share"

new_case 'backup com alvos'
run --backup codex
assert_status 2
assert_contains 'Uso:'
run --backup --claude
assert_status 2

new_case 'link para o checkout fora de ai-docs'
mkdir -p "$home/.claude/agents"
ln -s "$repo/agents/claude/zion-coder.md" "$home/.claude/agents/mine-link.md"
ln -s "${repo}-other/x" "$home/.claude/agents/other-link.md"
run --list full
assert_contains "  - $home/.claude/agents/mine-link.md"
assert_not_contains "other-link.md"

new_case 'backup delega ao aidoc'
stub="$root/stub-repo"
rm -rf "$stub"
mkdir -p "$stub/scripts"
cp "$repo/setup.sh" "$stub/setup.sh"
printf 'printf "aidoc %%s\\n" "$*"\n' > "$stub/scripts/aidoc.sh"
status=0
output=$(sh "$stub/setup.sh" --backup 2>&1 < "$stdin_file") || status=$?
assert_status 0
assert_contains 'aidoc --backup'
status=0
output=$(sh "$stub/setup.sh" --backup --yes 2>&1 < "$stdin_file") || status=$?
assert_contains 'aidoc --backup --yes'

for mode in --install --list; do
  new_case "HOME vazio em $mode"
  status=0
  output=$(cd "$root/case-$case_number" && HOME='' sh "$repo/setup.sh" $mode codex --yes 2>&1 < "$stdin_file") || status=$?
  assert_status 1
  assert_contains 'HOME inválido'
  assert_not_contains 'Baixando'
  assert_absent "$home/.local"

  new_case "HOME relativo em $mode"
  status=0
  output=$(cd "$root/case-$case_number" && HOME=home sh "$repo/setup.sh" $mode codex --yes 2>&1 < "$stdin_file") || status=$?
  assert_status 1
  assert_contains 'HOME inválido'
  assert_absent "$home/.local"
  assert_absent "$home/.agents"

  new_case "HOME raiz em $mode"
  status=0
  output=$(HOME=/ sh "$repo/setup.sh" $mode codex --yes 2>&1 < "$stdin_file") || status=$?
  assert_status 1
  assert_contains 'HOME inválido'

  new_case "HOME com .. em $mode"
  status=0
  output=$(HOME="$home/../home" sh "$repo/setup.sh" $mode codex --yes 2>&1 < "$stdin_file") || status=$?
  assert_status 1
  assert_contains 'HOME inválido'
  assert_absent "$home/.local"
  assert_absent "$home/.agents"
done

new_case 'pasta de skills symlink para fora e vazia'
outside="$root/case-$case_number/outside"
mkdir -p "$outside" "$home/.agents"
ln -s "$outside" "$home/.agents/skills"
run --install codex --yes
assert_status 1
assert_contains 'recusad'
assert_no_skills_in "$outside"
assert_absent "$share"
run --list codex
assert_status 0

new_case 'pasta de agents symlink para fora e vazia'
outside="$root/case-$case_number/outside"
mkdir -p "$outside" "$home/.claude"
ln -s "$outside" "$home/.claude/agents"
run --install full --yes
assert_status 1
assert_contains 'recusad'
assert_absent "$outside/zion-coder.md"
assert_absent "$home/.claude/skills"
assert_absent "$share"

new_case 'ancestral inexistente de skills resolve para fora'
outside="$root/case-$case_number/outside"
mkdir -p "$outside"
ln -s "$outside" "$home/.config"
run --install opencode --yes
assert_status 1
assert_contains 'recusad'
assert_absent "$outside/opencode"
assert_absent "$share"

new_case 'instalador nao usa diretorio compartilhado externo'
outside="$root/case-$case_number/outside"
mkdir -p "$outside"
ln -s "$outside" "$home/.local"
run --install claude --yes
assert_status 0
assert_absent "$outside/share"
assert_skills_in "$home/.claude/skills"

new_case 'sem entradas a limpar instala'
run --install claude --yes
assert_status 0
assert_contains '(nada)'
assert_skills_in "$home/.claude/skills"


seed_content_state() {
  mkdir -p "$home/.claude/agents" "$home/.codex/agents" "$home/.pi/agent/agents"
  mkdir -p "$home/.claude/skills/real-skill" "$home/.agents/skills" "$home/.pi/agent/skills" "$home/third"
  printf 'meu claude\n' > "$home/.claude/CLAUDE.md"
  printf 'meu codex\n' > "$home/.codex/AGENTS.md"
  printf 'meu pi\n' > "$home/.pi/agent/AGENTS.md"
  printf 'agente meu\n' > "$home/.claude/agents/mine.md"
  printf 'agente codex\n' > "$home/.codex/agents/mine.toml"
  printf 'agente pi\n' > "$home/.pi/agent/agents/mine.md"
  ln -s "$repo/agents/claude/zion-coder.md" "$home/.claude/agents/zion-coder.md"
  ln -s "$repo/agents/codex/zion-coder.toml" "$home/.codex/agents/zion-coder.toml"
  ln -s "$repo/agents/pi-extension/zion-coder.md" "$home/.pi/agent/agents/zion-coder.md"
  printf 'real\n' > "$home/.claude/agents/zion-scout.md"
  mkdir -p "$home/.claude/skills/zion-coding-standards"
  printf 'dono\n' > "$home/.claude/skills/zion-coding-standards/SKILL.md"
  ln -s "$home/third" "$home/.agents/skills/third-link"
  ln -s "$home/third" "$home/.pi/agent/skills/third-link"
  ln -s "$home/third" "$home/.claude/skills/third-link"
  mkdir -p "$home/.local/share/ai-docs" "$home/.local/share/ai-forge"
  mkdir -p "$home/.gemini"
  ln -s "$home/.local/share/ai-docs/GEMINI.md" "$home/.gemini/GEMINI.md"
}

snapshot_agents() {
  for item in .claude/CLAUDE.md .codex/AGENTS.md .pi/agent/AGENTS.md .claude/agents/mine.md .codex/agents/mine.toml .pi/agent/agents/mine.md .claude/agents/zion-scout.md; do
    if [ -e "$home/$item" ]; then cat "$home/$item"; fi
  done
  for item in .claude/agents .codex/agents .pi/agent/agents; do
    ls -A "$home/$item" 2>/dev/null || true
  done
  for item in .claude/agents/zion-coder.md .codex/agents/zion-coder.toml .pi/agent/agents/zion-coder.md; do
    readlink "$home/$item" 2>/dev/null || true
  done
}

snapshot_skills() {
  for item in .claude/skills .agents/skills .pi/agent/skills .gemini/antigravity/skills .config/opencode/skills .copilot/skills; do
    if [ -d "$home/$item" ]; then
      printf '%s\n' "$item"
      ls -A "$home/$item"
      for entry in "$home/$item"/* "$home/$item"/.[!.]*; do
        [ -e "$entry" ] || [ -L "$entry" ] || continue
        if [ -L "$entry" ]; then readlink "$entry"; elif [ -f "$entry" ]; then cat "$entry"; elif [ -f "$entry/SKILL.md" ]; then cat "$entry/SKILL.md"; fi
      done
    fi
  done
}

assert_legacy_intact() {
  assert_exists "$home/.local/share/ai-docs"
  assert_exists "$home/.local/share/ai-forge"
  assert_exists "$home/.gemini/GEMINI.md"
}

assert_agent_links_absent() {
  assert_link "$home/.claude/agents/zion-coder.md" "$repo/agents/claude/zion-coder.md"
  assert_absent "$home/.claude/agents/zion-reviewer.md"
  assert_absent "$home/.codex/agents/zion-reviewer.toml"
  assert_absent "$home/.pi/agent/agents/zion-reviewer.md"
}

for target in claude-full codex-full pi all full; do
  new_case "skills so skills com $target"
  seed_content_state
  before=$(snapshot_agents)
  run --install "$target" --skills --yes
  assert_status 0
  assert_not_contains 'CLAUDE.md'
  assert_not_contains 'instruções'
  assert_not_contains '/agents/'
  after=$(snapshot_agents)
  if [ "$before" = "$after" ]; then pass; else fail "agentes ou instruções alterados com $target"; fi
  assert_agent_links_absent
  assert_legacy_intact
  case "$target" in
    claude-full|all|full) assert_link "$home/.claude/skills/zion-coding-standards" "$repo/skills/zion-coding-standards" ;;
  esac
  case "$target" in
    codex-full|all|full) assert_link "$home/.agents/skills/zion-coding-standards" "$repo/skills/zion-coding-standards" ;;
  esac
  case "$target" in
    pi|all) assert_link "$home/.pi/agent/skills/zion-coding-standards" "$repo/skills/zion-coding-standards" ;;
  esac
done

new_case 'skills preserva bytes dos arquivos de instrucoes'
seed_content_state
cp "$home/.claude/CLAUDE.md" "$root/claude.before"
cp "$home/.codex/AGENTS.md" "$root/codex.before"
cp "$home/.pi/agent/AGENTS.md" "$root/pi.before"
run --install all --skills --yes
assert_status 0
if cmp -s "$root/claude.before" "$home/.claude/CLAUDE.md" && cmp -s "$root/codex.before" "$home/.codex/AGENTS.md" && cmp -s "$root/pi.before" "$home/.pi/agent/AGENTS.md"; then pass; else fail 'instruções alteradas byte a byte'; fi
assert_file_lacks "$home/.claude/CLAUDE.md" 'zion-ai:start'

new_case 'skills list nao mostra agentes nem instrucoes'
run --list all --skills
assert_status 0
assert_contains 'Conteúdo: só skills'
assert_contains "$home/.claude/skills/zion-coding-standards -> $repo/skills/zion-coding-standards"
assert_not_contains "$home/.claude/agents"
assert_not_contains 'CLAUDE.md'
assert_not_contains 'Instruções locais'

new_case 'skills com full preserva legado'
seed_content_state
run --list full --skills
assert_not_contains "$home/.local/share/ai-docs"
assert_not_contains "$home/.gemini/GEMINI.md"

new_case 'skills ainda remove links e move reais de skills'
seed_content_state
run --install claude-full --skills --yes
assert_status 0
assert_link "$home/.claude/skills/zion-coding-standards" "$repo/skills/zion-coding-standards"
assert_absent "$home/.claude/skills/third-link"
assert_absent "$home/.claude/skills/real-skill"
backups=$(ls "$home/.claude/skills" | grep -c 'backup-' || true)
if [ "$backups" -ge 1 ]; then pass; else fail 'sem backup de skills'; fi

for target in claude-full codex-full pi all full; do
  new_case "agents so agentes com $target"
  seed_content_state
  before=$(snapshot_skills)
  run --install "$target" --agents --yes
  assert_status 0
  assert_not_contains 'skills/zion'
  after=$(snapshot_skills)
  if [ "$before" = "$after" ]; then pass; else fail "skills alteradas com $target"; fi
  assert_absent "$home/.gemini/antigravity"
  assert_absent "$home/.config/opencode"
  assert_absent "$home/.copilot"
  assert_exists "$home/.claude/skills/real-skill"
  assert_exists "$home/.claude/skills/third-link"
  assert_exists "$home/.agents/skills/third-link"
  assert_file_contains "$home/.claude/skills/zion-coding-standards/SKILL.md" dono
  assert_legacy_intact
  case "$target" in
    claude-full|all|full)
      assert_link "$home/.claude/agents/zion-reviewer.md" "$repo/agents/claude/zion-reviewer.md"
      assert_file_contains "$home/.claude/CLAUDE.md" 'zion-ai:start'
      assert_file_contains "$home/.claude/CLAUDE.md" 'meu claude' ;;
  esac
  case "$target" in
    codex-full|all|full)
      assert_link "$home/.codex/agents/zion-reviewer.toml" "$repo/agents/codex/zion-reviewer.toml"
      assert_file_contains "$home/.codex/AGENTS.md" 'zion-ai:start' ;;
  esac
  case "$target" in
    pi|all)
      assert_link "$home/.pi/agent/agents/zion-reviewer.md" "$repo/agents/pi-extension/zion-reviewer.md"
      assert_file_contains "$home/.pi/agent/AGENTS.md" 'zion-ai:start' ;;
  esac
  assert_file_contains "$home/.claude/agents/mine.md" 'agente meu'
done

new_case 'agents list nao mostra skills'
run --list all --agents
assert_status 0
assert_contains 'Conteúdo: só agentes e instruções'
assert_contains "$home/.claude/CLAUDE.md"
assert_contains "$home/.codex/agents/zion-coder.toml -> $repo/agents/codex/zion-coder.toml"
assert_not_contains '/skills/'
assert_not_contains 'ignorado'

new_case 'agents move arquivo real de agente para backup'
seed_content_state
run --install claude-full --agents --yes
assert_status 0
assert_link "$home/.claude/agents/zion-scout.md" "$repo/agents/claude/zion-scout.md"
backups=$(ls "$home/.claude/agents" | grep -c 'zion-scout.md.backup-' || true)
if [ "$backups" -eq 1 ]; then pass; else fail 'backup do agente real ausente'; fi

new_case 'agents avisa alvos so de skills e segue'
run --install claude claude-full agy opencode copilot codex --agents --yes
assert_status 0
assert_contains 'Aviso: o alvo claude só tem skills'
assert_contains 'Aviso: o alvo agy só tem skills'
assert_contains 'Aviso: o alvo opencode só tem skills'
assert_contains 'Aviso: o alvo copilot só tem skills'
assert_contains 'Aviso: o alvo codex só tem skills'
assert_contains 'Alvos: claude-full'
assert_link "$home/.claude/agents/zion-coder.md" "$repo/agents/claude/zion-coder.md"
assert_absent "$home/.claude/skills"
assert_absent "$home/.agents"
assert_absent "$home/.gemini"
assert_absent "$home/.config"
assert_absent "$home/.copilot"

new_case 'agents sem alvo com agentes falha sem alterar'
seed_content_state
before=$(snapshot_agents; snapshot_skills)
run --install claude agy opencode copilot codex --agents --yes
assert_status 1
assert_contains 'Nenhum alvo selecionado tem agentes'
after=$(snapshot_agents; snapshot_skills)
if [ "$before" = "$after" ]; then pass; else fail 'estado alterado'; fi
assert_legacy_intact
assert_absent "$home/.gemini/antigravity"

new_case 'agents list sem alvo com agentes falha'
run --list claude --agents
assert_status 1
assert_contains 'Nenhum alvo selecionado tem agentes'

new_case 'agents com menu filtra alvos'
feed '4 9
'
run --list --agents
assert_status 0
assert_contains 'Aviso: o alvo claude só tem skills'
assert_contains 'Alvos: claude-full'

new_case 'agents com full nao limpa legado'
seed_content_state
run --install full --agents --yes
assert_status 0
assert_legacy_intact
assert_not_contains "$home/.local/share/ai-docs"

new_case 'full completo ainda limpa legado'
seed_content_state
run --install full --yes
assert_status 0
assert_absent "$home/.local/share/ai-docs"
assert_absent "$home/.local/share/ai-forge"
assert_absent "$home/.gemini/GEMINI.md"

new_case 'skills e agents juntos equivalem a tudo'
run --list full --skills --agents
assert_status 0
assert_not_contains 'Conteúdo:'
assert_contains "$home/.claude/CLAUDE.md"
assert_contains "$home/.claude/skills/zion-coding-standards"
seed_content_state
run --install full --skills --agents --yes
assert_status 0
assert_absent "$home/.local/share/ai-docs"
assert_link "$home/.claude/agents/zion-reviewer.md" "$repo/agents/claude/zion-reviewer.md"
assert_link "$home/.claude/skills/zion-coding-standards" "$repo/skills/zion-coding-standards"

for flags in --skills --agents '--skills --agents'; do
  new_case "backup com $flags invalido"
  seed_content_state
  before=$(snapshot_agents; snapshot_skills)
  status=0
  output=$(sh "$repo/setup.sh" --backup $flags --yes 2>&1 < "$stdin_file") || status=$?
  assert_status 2
  assert_contains 'Uso:'
  after=$(snapshot_agents; snapshot_skills)
  if [ "$before" = "$after" ]; then pass; else fail 'estado alterado'; fi
done

new_case 'help mostra flags de conteudo'
run --help
assert_contains '--skills'
assert_contains '--agents'

new_case 'force com skills'
seed_content_state
before=$(snapshot_agents)
run --force claude-full --skills
assert_status 0
after=$(snapshot_agents)
if [ "$before" = "$after" ]; then pass; else fail 'agentes alterados'; fi
assert_link "$home/.claude/skills/zion-coding-standards" "$repo/skills/zion-coding-standards"

if [ -x "$basic/script" ]; then
  have_pty=yes
else
  have_pty=no
  printf 'AVISO: script ausente, testes de terminal interativo pulados\n'
fi

if [ "$have_pty" = yes ]; then
  new_case 'tty install sem alvo pergunta alvos e conteudo'
  feed '9
2
s
'
  run_tty --install
  assert_status 0
  assert_contains 'Conteúdo da instalação'
  assert_contains 'Conteúdo: só skills'
  assert_link "$home/.claude/skills/zion-coding-standards" "$repo/skills/zion-coding-standards"
  assert_absent "$home/.claude/agents/zion-coder.md"
  assert_absent "$home/.claude/CLAUDE.md"

  new_case 'tty install sem alvo conteudo agents'
  feed '9
3
s
'
  run_tty --install
  assert_status 0
  assert_link "$home/.claude/agents/zion-coder.md" "$repo/agents/claude/zion-coder.md"
  assert_absent "$home/.claude/skills"

  new_case 'tty install sem alvo enter vazio e tudo'
  feed '9

s
'
  run_tty --install
  assert_status 0
  assert_link "$home/.claude/agents/zion-coder.md" "$repo/agents/claude/zion-coder.md"
  assert_link "$home/.claude/skills/zion-coding-standards" "$repo/skills/zion-coding-standards"

  new_case 'tty install com alvo pergunta so conteudo'
  feed '2
s
'
  run_tty --install --claude
  assert_status 0
  assert_contains 'Conteúdo da instalação'
  assert_not_contains 'Alvos de instalação'
  assert_contains 'Conteúdo: só skills'
  assert_absent "$home/.claude/agents/zion-coder.md"

  new_case 'tty install com alvo conteudo invalido'
  feed '7
s
'
  run_tty --install --claude
  assert_status 1
  assert_contains 'Opção inválida'
  assert_absent "$home/.claude"

  new_case 'tty install conteudo EOF'
  feed ''
  run_tty --install --pi
  assert_failure
  assert_absent "$home/.pi"

  new_case 'tty install alvos EOF'
  feed ''
  run_tty --install
  assert_failure
  assert_absent "$home/.claude"

  new_case 'tty install alvos so skills nao pergunta conteudo'
  feed 's
'
  run_tty --install claude agy
  assert_status 0
  assert_not_contains 'Conteúdo da instalação'
  assert_link "$home/.claude/skills/zion-coding-standards" "$repo/skills/zion-coding-standards"

  new_case 'tty install com flag nao pergunta conteudo'
  feed 's
'
  run_tty --install --claude --skills
  assert_status 0
  assert_not_contains 'Conteúdo da instalação'
  assert_absent "$home/.claude/agents/zion-coder.md"

  new_case 'tty install sem alvo e com flag pergunta alvos'
  feed '9
s
'
  run_tty --install --agents
  assert_status 0
  assert_contains 'Alvos de instalação'
  assert_not_contains 'Conteúdo da instalação'
  assert_absent "$home/.claude/skills"

  new_case 'tty install yes nao pergunta'
  feed ''
  run_tty --install --claude --yes
  assert_status 0
  assert_not_contains 'Conteúdo da instalação'
  assert_link "$home/.claude/agents/zion-coder.md" "$repo/agents/claude/zion-coder.md"
  assert_link "$home/.claude/skills/zion-coding-standards" "$repo/skills/zion-coding-standards"

  new_case 'tty install yes sem alvo mostra uso'
  feed ''
  run_tty --install --yes
  assert_status 0
  assert_contains 'Uso: sh setup.sh --list'

  new_case 'tty install confirmacao negada'
  feed '1
n
'
  run_tty --install --claude
  assert_status 1
  assert_contains 'Setup cancelado'
  assert_absent "$home/.claude/skills"

  new_case 'tty list nao pergunta conteudo'
  feed ''
  run_tty --list --claude
  assert_status 0
  assert_not_contains 'Conteúdo da instalação'
fi

new_case 'pipe install com alvo nao pergunta conteudo'
feed 's
'
run --install --claude
assert_status 0
assert_not_contains 'Conteúdo da instalação'
assert_link "$home/.claude/agents/zion-coder.md" "$repo/agents/claude/zion-coder.md"
assert_link "$home/.claude/skills/zion-coding-standards" "$repo/skills/zion-coding-standards"

new_case 'pipe install sem alvo mostra uso'
feed '9
s
'
run --install
assert_status 0
assert_contains 'Uso: sh setup.sh --list'
assert_absent "$home/.claude"

new_case 'menu de alvos explica opcoes'
feed '9
'
run --list
assert_contains '4) claude'
assert_contains 'só skills'
assert_contains '9) claude-full'
assert_contains 'skills, agentes e instruções'

seed_legacy() {
  mkdir -p "$home/.local/share/ai-docs" "$home/.local/share/ai-forge"
}

make_fake_checkout() {
  fake="$home/checkout"
  mkdir -p "$fake"
  cp -R "$repo/skills" "$repo/agents" "$fake/"
  cp "$repo/setup.sh" "$repo/skills.txt" "$repo/AGENTS.md" "$fake/"
  mkdir -p "$fake/scripts"
}

run_fake() {
  status=0
  output=$(sh "$fake/setup.sh" "$@" 2>&1 < "$stdin_file") || status=$?
}

new_case 'skills compartilhadas por link com skill real'
mkdir -p "$home/.agents/skills/zion-coding-standards" "$home/.claude"
printf 'real\n' > "$home/.agents/skills/zion-coding-standards/SKILL.md"
ln -s "$home/.agents/skills" "$home/.claude/skills"
seed_legacy
run --install full --yes
assert_status 0
assert_link "$home/.agents/skills/zion-coding-standards" "$repo/skills/zion-coding-standards"
count=$(ls "$home/.agents/skills" | grep -c 'zion-coding-standards.backup-' || true)
if [ "$count" -eq 1 ]; then pass; else fail "backups de skill compartilhada: $count"; fi
assert_absent "$home/.local/share/ai-docs"

new_case 'pasta de skills link quebrado aborta sem apagar legado'
mkdir -p "$home/.claude"
ln -s "$home/nowhere" "$home/.claude/skills"
seed_legacy
run --install full --yes
assert_failure
assert_contains 'recusad'
assert_legacy_intact_dirs() { assert_exists "$home/.local/share/ai-docs"; assert_exists "$home/.local/share/ai-forge"; }
assert_legacy_intact_dirs
assert_absent "$home/.agents"
assert_absent "$home/.codex"
if [ -L "$home/.claude/skills" ] && [ "$(readlink "$home/.claude/skills")" = "$home/nowhere" ]; then pass; else fail 'link quebrado alterado'; fi

new_case 'pasta de skills que e arquivo aborta'
mkdir -p "$home/.claude"
printf 'x\n' > "$home/.claude/skills"
seed_legacy
run --install full --yes
assert_failure
assert_contains 'recusad'
assert_legacy_intact_dirs
assert_file_contains "$home/.claude/skills" x

new_case 'pasta de agents somente leitura aborta sem apagar legado'
mkdir -p "$home/.claude/agents"
ln -s "$repo/agents/claude/zion-coder.md" "$home/.claude/agents/zion-coder.md"
chmod 555 "$home/.claude/agents"
seed_legacy
run --install full --yes
status_saved=$status
chmod 755 "$home/.claude/agents"
status=$status_saved
assert_failure
assert_contains 'recusad'
assert_legacy_intact_dirs
assert_link "$home/.claude/agents/zion-coder.md" "$repo/agents/claude/zion-coder.md"
assert_absent "$home/.claude/skills"

for flag in '' --skills --agents; do
  new_case "destino dentro do checkout com ${flag:-tudo}"
  make_fake_checkout
  mkdir -p "$home/.claude"
  case "$flag" in
    --agents) ;;
    *) ln -s "$fake/skills" "$home/.claude/skills" ;;
  esac
  case "$flag" in
    --skills) ;;
    *) ln -s "$fake/agents/claude" "$home/.claude/agents" ;;
  esac
  seed_legacy
  before=$(ls -R "$fake")
  run_fake --install full $flag --yes
  assert_failure
  assert_contains 'recusad'
  after=$(ls -R "$fake")
  if [ "$before" = "$after" ]; then pass; else fail 'checkout alterado'; fi
  assert_legacy_intact_dirs
  assert_absent "$home/.agents"
done

new_case 'link pessoal com nome de agente aparece em removidos'
mkdir -p "$home/mine" "$home/.claude/agents" "$home/.codex/agents" "$home/.pi/agent/agents"
: > "$home/mine/a"
ln -s "$home/mine/a" "$home/.claude/agents/zion-perf.md"
ln -s "$home/mine/a" "$home/.codex/agents/zion-perf.toml"
ln -s "$home/mine/a" "$home/.pi/agent/agents/zion-perf.md"
run --list all
assert_contains "  - $home/.claude/agents/zion-perf.md"
assert_contains "  - $home/.codex/agents/zion-perf.toml"
assert_contains "  - $home/.pi/agent/agents/zion-perf.md"

new_case 'pi fora da home com full e skills'
outside="$root/case-$case_number/outside"
mkdir -p "$outside"
status=0
output=$(PI_CODING_AGENT_DIR="$outside" sh "$repo/setup.sh" --install full --skills --yes 2>&1 < "$stdin_file") || status=$?
assert_status 0
assert_not_contains 'Pi:'
assert_absent "$outside/agents"
assert_link "$home/.claude/skills/zion-coding-standards" "$repo/skills/zion-coding-standards"

new_case 'pi fora da home com full e agents segue recusado'
outside="$root/case-$case_number/outside"
mkdir -p "$outside"
status=0
output=$(PI_CODING_AGENT_DIR="$outside" sh "$repo/setup.sh" --install full --agents --yes 2>&1 < "$stdin_file") || status=$?
assert_status 1
assert_contains 'recusad'

new_case 'plano mostra Pi so quando recebe algo'
run --list full --skills
assert_not_contains 'Pi:'
run --list pi --skills
assert_contains 'Pi:'
run --list full --agents
assert_contains 'Pi:'

new_case 'texto de full menciona Pi'
run --help
assert_contains 'full         Claude Code e Codex completos, agentes e instruções do Pi'
feed '9
'
run --list
assert_contains 'agentes e instruções do Pi'
feed ''

new_case 'HOME com tab recusado'
tab_home="$root/case-$case_number/ho	me"
mkdir -p "$tab_home"
status=0
output=$(HOME="$tab_home" sh "$repo/setup.sh" --install claude --yes 2>&1 < "$stdin_file") || status=$?
assert_status 1
assert_contains 'HOME inválido'
assert_absent "$tab_home/.claude"

new_case 'HOME com quebra de linha recusado'
nl_home="$root/case-$case_number/ho
me"
mkdir -p "$nl_home"
status=0
output=$(HOME="$nl_home" sh "$repo/setup.sh" --install claude --yes 2>&1 < "$stdin_file") || status=$?
assert_status 1
assert_contains 'HOME inválido'
assert_absent "$nl_home/.claude"

new_case 'PI_CODING_AGENT_DIR com tab e quebra de linha recusado'
pi_tab="$home/p	i"
pi_nl="$home/p
i"
status=0
output=$(PI_CODING_AGENT_DIR="$pi_tab" sh "$repo/setup.sh" --install pi --yes 2>&1 < "$stdin_file") || status=$?
assert_status 1
assert_contains 'PI_CODING_AGENT_DIR inválido'
assert_absent "$pi_tab"
status=0
output=$(PI_CODING_AGENT_DIR="$pi_nl" sh "$repo/setup.sh" --install pi --yes 2>&1 < "$stdin_file") || status=$?
assert_status 1
assert_contains 'PI_CODING_AGENT_DIR inválido'
assert_absent "$pi_nl"

new_case 'synced e impeccable sao preservados'
mkdir -p "$home/third" "$home/.claude/skills/synced" "$home/.agents/skills/synced" "$home/.agents/skills/old-skill"
printf 'conta\n' > "$home/.claude/skills/synced/SKILL.md"
ln -s "$home/third" "$home/.claude/skills/impeccable"
ln -s "$home/third" "$home/.agents/skills/impeccable"
run --list full
assert_not_contains "skills/synced"
assert_not_contains "skills/impeccable"
assert_contains 'synced'
assert_contains "  - $home/.agents/skills/old-skill"
run --install full --yes
assert_status 0
assert_file_contains "$home/.claude/skills/synced/SKILL.md" conta
assert_exists "$home/.agents/skills/synced"
assert_link "$home/.claude/skills/impeccable" "$home/third"
assert_link "$home/.agents/skills/impeccable" "$home/third"
assert_absent "$home/.agents/skills/old-skill"
ls "$home/.claude/skills" "$home/.agents/skills" | grep -q backup-.*synced && fail 'synced em backup' || pass

new_case 'agentes de Claude e Pi na mesma pasta real colidem'
mkdir -p "$home/.claude/agents" "$home/.pi/agent"
ln -s "$home/.claude/agents" "$home/.pi/agent/agents"
seed_legacy
before=$(ls -A "$home/.claude/agents")
run --install full --yes
assert_failure
assert_contains 'recusad'
assert_legacy_intact_dirs
after=$(ls -A "$home/.claude/agents")
if [ "$before" = "$after" ]; then pass; else fail 'agentes alterados'; fi
assert_absent "$home/.claude/skills"

new_case 'agentes de Claude e Pi com PI_CODING_AGENT_DIR igual a pasta do Claude'
mkdir -p "$home/.claude"
status=0
output=$(PI_CODING_AGENT_DIR="$home/.claude" sh "$repo/setup.sh" --install claude-full pi --agents --yes 2>&1 < "$stdin_file") || status=$?
assert_failure
assert_contains 'recusad'
assert_absent "$home/.claude/agents"

new_case 'agentes de Claude e Codex na mesma pasta real funcionam'
mkdir -p "$home/.claude/agents" "$home/.codex"
ln -s "$home/.claude/agents" "$home/.codex/agents"
run --install claude-full codex-full --agents --yes
assert_status 0
assert_link "$home/.claude/agents/zion-coder.md" "$repo/agents/claude/zion-coder.md"
assert_link "$home/.claude/agents/zion-coder.toml" "$repo/agents/codex/zion-coder.toml"

new_case 'destino de skills dentro do legado com limpeza ativa'
mkdir -p "$home/.local/share/ai-docs/skills/zion-coding-standards" "$home/.claude"
printf 'real\n' > "$home/.local/share/ai-docs/skills/zion-coding-standards/SKILL.md"
ln -s "$home/.local/share/ai-docs/skills" "$home/.claude/skills"
run --install full --yes
assert_failure
assert_contains 'recusad'
assert_file_contains "$home/.local/share/ai-docs/skills/zion-coding-standards/SKILL.md" real
assert_absent "$home/.agents"

new_case 'destino de instrucoes dentro do legado com limpeza ativa'
mkdir -p "$home/.local/share/ai-docs/codex"
ln -s "$home/.local/share/ai-docs/codex" "$home/.codex"
run --install full --yes
assert_failure
assert_contains 'recusad'
assert_absent "$home/.local/share/ai-docs/codex/AGENTS.md"
assert_absent "$home/.claude"

new_case 'destino dentro do legado sem limpeza ativa continua valido'
mkdir -p "$home/.local/share/ai-docs/skills" "$home/.claude"
ln -s "$home/.local/share/ai-docs/skills" "$home/.claude/skills"
run --install claude-full --skills --yes
assert_status 0
assert_link "$home/.local/share/ai-docs/skills/zion-coding-standards" "$repo/skills/zion-coding-standards"

new_case 'checkout dentro de caminho de remocao'
make_fake_checkout
mkdir -p "$home/.local/share/ai-docs"
mv "$fake" "$home/.local/share/ai-docs/checkout"
fake="$home/.local/share/ai-docs/checkout"
run_fake --install full --yes
assert_failure
assert_contains 'recusad'
assert_exists "$fake/setup.sh"
assert_exists "$fake/skills/zion-coding-standards/SKILL.md"
assert_absent "$home/.claude"

new_case 'checkout dentro de pasta que iria para backup'
make_fake_checkout
mkdir -p "$home/.agents/skills"
mv "$fake" "$home/.agents/skills/mycheckout"
fake="$home/.agents/skills/mycheckout"
run_fake --install codex-full --yes
assert_failure
assert_contains 'recusad'
assert_exists "$fake/setup.sh"
assert_exists "$fake/skills/zion-coding-standards/SKILL.md"

new_case 'varias homes de Claude e Codex'
mkdir -p "$home/.claude-a" "$home/.codex-a"
printf 'Minha regra pessoal\n' > "$home/.claude-a/CLAUDE.md"
printf 'Minha regra pessoal\n' > "$home/.codex-a/AGENTS.md"
run --install "--claude=$home/.claude-a" '--claude=~/.claude b/' '--codex=~/.codex-a' '--codex=~/.codex-b' --yes
assert_status 0
for directory in "$home/.claude-a" "$home/.claude b"; do
  assert_skills_in "$directory/skills"
  assert_link "$directory/agents/zion-coder.md" "$repo/agents/claude/zion-coder.md"
  assert_file_contains "$directory/CLAUDE.md" '# Zion AI'
done
for directory in "$home/.codex-a" "$home/.codex-b"; do
  assert_link "$directory/agents/zion-coder.toml" "$repo/agents/codex/zion-coder.toml"
  assert_file_contains "$directory/AGENTS.md" '# Zion AI'
  assert_absent "$directory/skills"
done
assert_file_contains "$home/.claude-a/CLAUDE.md" 'Minha regra pessoal'
assert_file_contains "$home/.codex-a/AGENTS.md" 'Minha regra pessoal'
assert_skills_in "$home/.agents/skills"
assert_absent "$home/.claude"
assert_absent "$home/.codex"
run --install '--claude=~/.claude-a' '--claude=~/.claude b' '--codex=~/.codex-a' '--codex=~/.codex-b' --yes
assert_status 0
assert_skills_in "$home/.claude b/skills"
assert_not_contains 'movido para backup:'
assert_not_contains 'instruções atualizadas'

new_case 'list com varias homes nao altera nada'
mkdir -p "$home/.codex-b"
printf 'x\n' > "$home/.codex-b/AGENTS.override.md"
run --list '--claude=~/.claude-a' '--codex=~/.codex-a' '--codex=~/.codex-b'
assert_status 0
assert_contains "Claude Code: $home/.claude-a"
assert_contains "Codex: $home/.codex-a"
assert_contains "Codex: $home/.codex-b"
assert_contains "dá prioridade a $home/.codex-b/AGENTS.override.md"
assert_not_contains "dá prioridade a $home/.codex-a/AGENTS.override.md"
count=$(printf '%s\n' "$output" | grep -c "^  $home/.agents/skills/zion-coding-standards ->" || true)
if [ "$count" -eq 1 ]; then pass; else fail "link de skill do Codex repetido: $count"; fi
assert_absent "$home/.claude-a"
assert_absent "$home/.codex-a"
assert_absent "$home/.agents"

new_case 'home custom com --skills e --agents'
run --install '--claude=~/.claude-a' --skills --yes
assert_status 0
assert_skills_in "$home/.claude-a/skills"
assert_absent "$home/.claude-a/agents"
assert_absent "$home/.claude-a/CLAUDE.md"
run --install '--claude=~/.claude-b' --agents --yes
assert_status 0
assert_absent "$home/.claude-b/skills"
assert_link "$home/.claude-b/agents/zion-coder.md" "$repo/agents/claude/zion-coder.md"

new_case 'CLAUDE_CONFIG_DIR e CODEX_HOME valem sem caminho'
CLAUDE_CONFIG_DIR="$home/.claude-env"; CODEX_HOME="$home/.codex-env"; export CLAUDE_CONFIG_DIR CODEX_HOME
run --install --claude --codex --yes
assert_status 0
assert_skills_in "$home/.claude-env/skills"
assert_file_contains "$home/.claude-env/CLAUDE.md" '# Zion AI'
assert_file_contains "$home/.codex-env/AGENTS.md" '# Zion AI'
assert_absent "$home/.claude"
assert_absent "$home/.codex"

new_case 'caminho explicito vence a variavel de ambiente'
CLAUDE_CONFIG_DIR="$home/.claude-env"; CODEX_HOME="$home/.codex-env"; export CLAUDE_CONFIG_DIR CODEX_HOME
run --install '--claude=~/.claude-a' '--codex=~/.codex-a' --yes
assert_status 0
assert_exists "$home/.claude-a/CLAUDE.md"
assert_exists "$home/.codex-a/AGENTS.md"
assert_absent "$home/.claude-env"
assert_absent "$home/.codex-env"

new_case 'variavel invalida so bloqueia o proprio runtime'
CLAUDE_CONFIG_DIR=relativo; export CLAUDE_CONFIG_DIR
run --install --claude --yes
assert_failure
assert_contains 'CLAUDE_CONFIG_DIR inválido'
run --install --codex --yes
assert_status 0
assert_file_contains "$home/.codex/AGENTS.md" '# Zion AI'

new_case 'homes custom invalidas'
for value in '' relativo '~' '~/' '~/a/../b' / "$home/" "~/a$(printf '\t')b" "~/a
~/b"; do
  for flag in --claude --codex; do
    run --install "$flag=$value" --yes
    assert_failure
    assert_contains "$flag inválido"
  done
done
assert_absent "$home/.agents"
run --install '--claude=~/.claude-a' "--claude=$root/outside/claude" --yes
assert_failure
assert_contains 'Destino fora da pasta pessoal recusado'
assert_absent "$root/outside"
assert_absent "$home/.claude-a"

new_case 'homes que apontam para a mesma pasta real'
mkdir -p "$home/.claude-a/agents" "$home/shared" "$home/.codex-a" "$home/.codex-b"
ln -s "$home/.claude-a" "$home/.claude-b"
ln -s "$home/shared" "$home/.codex-a/agents"
ln -s "$home/shared" "$home/.codex-b/agents"
printf 'pessoal\n' > "$home/.claude-a/agents/zion-coder.md"
printf 'pessoal\n' > "$home/shared/zion-coder.toml"
run --install '--claude=~/.claude-a' '--claude=~/.claude-b' '--codex=~/.codex-a' '--codex=~/.codex-b' --yes
assert_status 0
assert_link "$home/.claude-a/agents/zion-coder.md" "$repo/agents/claude/zion-coder.md"
assert_link "$home/shared/zion-coder.toml" "$repo/agents/codex/zion-coder.toml"
count=$(printf '%s\n' "$output" | grep -c 'movido para backup: ' || true)
if [ "$count" -eq 2 ]; then pass; else fail "backups esperados 2, obtidos $count"; fi

new_case 'sudo recusado'
mkdir -p "$root/fake-root"
rm -f "$root/fake-root/id"
printf '#!/bin/sh\nprintf "0\\n"\n' > "$root/fake-root/id"
chmod +x "$root/fake-root/id"
PATH="$root/fake-root:$basic"
SUDO_USER=alguem; export SUDO_USER
for mode in --list --install --backup; do
  run "$mode" --claude --yes
  assert_status 1
  assert_contains 'sem sudo'
done
assert_absent "$home/.claude"
run --help
assert_status 0
unset SUDO_USER
run --install --claude --yes
assert_status 0
PATH="$basic"
SUDO_USER=alguem; export SUDO_USER
if [ "$(id -u)" -ne 0 ]; then
  run --list --claude
  assert_status 0
fi
unset SUDO_USER

printf '\n%s verificações, %s falhas\n' "$checks" "$failures"
[ "$failures" -eq 0 ]
