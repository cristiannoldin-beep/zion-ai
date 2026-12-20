#!/bin/sh

message_file="$1"
types="feat|fix|docs|test|build|perf|style|refactor|chore|ci|raw|cleanup|remove|init"
pattern="^($types)(\([^)]+\))?!?: [^ ].*"
example="feat: Login page"

content=$(grep -v '^#' "$message_file")
subject=$(printf '%s\n' "$content" | sed -n '/./{p;q;}')

case "$subject" in
  Merge\ *|Revert\ *|fixup!\ *|squash!\ *|amend!\ *) exit 0 ;;
esac

if ! printf '%s\n' "$subject" | grep -Eq "$pattern"; then
  echo "commit bloqueado: mensagem fora do padrão de commits semânticos" >&2
  echo "  recebido: $subject" >&2
  echo "  esperado: tipo: Descrição  (ex.: $example)" >&2
  echo "  tipos: $types" >&2
  echo "  guia: docs/guia-commits.md no checkout do zion-ai" >&2
  exit 1
fi

if printf '%s\n' "$content" | grep -Eiq '^(co-authored-by:.*(claude|anthropic|openai|codex|copilot|gemini|cursor)|.*generated with .*(claude|codex|copilot))'; then
  echo "commit bloqueado: rodapé de IA (Co-Authored-By / Generated with) não é permitido" >&2
  exit 1
fi

description=$(printf '%s\n' "$subject" | sed -E "s/^($types)(\([^)]+\))?!?: //")
words=$(printf '%s\n' "$description" | wc -w)

if [ "$words" -gt 4 ]; then
  echo "aviso: a primeira linha tem $words palavras; o guia recomenda no máximo 4 (detalhes vão no corpo)" >&2
fi

exit 0
