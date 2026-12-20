# Ferramentas e memória dos agentes

O alvo `full` configura Claude Code e Codex. Use `claude-full` ou `codex-full` para instalar um runtime completo com skills, subagentes nativos, instruções globais e rtk. Os demais alvos instalam skills. Sem alvos, `setup.sh` abre um menu.

## Subagentes

Os caminhos abaixo são os padrões. Com `CLAUDE_CONFIG_DIR`, `CODEX_HOME` ou com `--claude=<pasta>` e `--codex=<pasta>`, o setup instala na home indicada.

O Claude Code lê os agentes em `~/.claude/agents/zion-*.md`. Os papéis de leitura usam apenas as ferramentas listadas no frontmatter. A skill de cada papel é declarada no campo `skills` do frontmatter e entra no contexto do subagente na partida, porque subagente com lista de ferramentas explícita não herda as skills da sessão principal. Coder, Reviewer e Designer também têm a ferramenta `Skill` para carregar a skill da stack ou o Impeccable sob demanda.

O Codex lê os agentes em `~/.codex/agents/zion-*.toml`. Os papéis de leitura recebem instruções para trabalhar sem editar e herdam as permissões da sessão principal. [Subagentes no Codex](https://learn.chatgpt.com/docs/agent-configuration/subagents)

Se houver um `~/.codex/AGENTS.override.md` com conteúdo, o Codex usará esse arquivo como instrução global. O setup preserva o override e instala o bloco do Zion em `~/.codex/AGENTS.md`. [Ordem de leitura do AGENTS.md no Codex](https://learn.chatgpt.com/docs/agent-configuration/agents-md)

## rtk

O setup usa `rtk init -g --auto-patch --no-trust-filters` para Claude Code e `rtk init -g --codex --no-trust-filters` para Codex quando o rtk está instalado. O RTK trabalha nos arquivos locais dos runtimes. Use `rtk` nos comandos suportados para reduzir a saída enviada ao modelo. `rtk gain` mostra a economia acumulada.

## Impeccable

Instalado do repositório oficial [`pbakaus/impeccable`](https://github.com/pbakaus/impeccable) (Apache 2.0) num commit fixado, em `~/.local/share/zion/impeccable`, e linkado como skill. Na primeira execução, o launcher baixa o binário dele e confere o checksum publicado no próprio repositório.

## ai-memory

O ai-memory tem instalador próprio (`ai-memory setup --yes`). O setup do zion-ai preserva as skills `ai-memory-*`. Confira a captura com `ai-memory doctor`.

Abra uma sessão gerenciada pelo ai-memory sem o sandbox externo. As permissões nativas do Claude Code e do Codex continuam valendo.

```sh
ai-memory run claude --no-jail
ai-memory run codex --no-jail
```

## Ferramentas locais

`scripts/agent_tools.py` continua sendo um instalador separado de ferramentas de apoio.
