# zion-ai

Regras, skills e perfis Zion para Claude Code, Codex e Pi.

## Papéis

| Papel | Função |
|---|---|
| Supervisor | Sessão principal: entende o pedido, planeja (12 seções), recomenda modelos, coordena e consolida |
| Scout | Investigação só de leitura para o Supervisor |
| Coder | Implementa o plano aprovado com TDD e cobertura de 100% |
| Reviewer | Revisão FACTORS (Flow, Architecture, Client, Types, Observability, Resilience, Security) |
| SecOps | Auditoria de segurança |
| Perf | Auditoria de performance |
| Designer | Especificação e auditoria de UI/UX |

Fluxo: Supervisor → aprovação do usuário → Coder → Reviewer (+ SecOps, Perf, Designer) → correções → Supervisor.

## Conteúdo

| Caminho | Conteúdo |
|---|---|
| `AGENTS.md` | Regras globais e fluxo |
| `skills/zion-*` | Skills (lista em `skills.txt` e `docs/skills.md`) |
| `agents/claude`, `agents/codex`, `agents/pi-extension` | Definições de perfis para os runtimes e a extensão zion-subagents |
| `docs/` | Modelos, stack, commits, ferramentas |
| `setup.sh` | Instalação |
| `agents/mark`, `skills/mark`, `skills/mave` | Backup, não instalados |

## Instalação

```sh
sh setup.sh --list [alvos...]            # mostra o que será removido, movido para backup e linkado
sh setup.sh --install [alvos...] [--yes] # instala os alvos escolhidos
sh setup.sh --install all                # instala o conteúdo para todos os alvos suportados
sh setup.sh --install --claude --codex   # configura Claude Code e Codex completos
sh setup.sh --install --pi               # instala skills, instruções e perfis para Pi
sh setup.sh --install                    # em terminal, pergunta os alvos e o conteúdo
sh setup.sh --install --claude           # em terminal, pergunta só o conteúdo (tudo, skills ou agentes)
sh setup.sh --install --claude --skills  # só skills, sem agentes nem instruções
sh setup.sh --install --codex --agents   # só agentes e instruções, sem skills
```

Para instalar em homes personalizadas, passe a pasta em `--claude=` e `--codex=`, quantas vezes precisar:

```sh
sh setup.sh --install --claude=~/.claude-a --codex=~/.codex-a --codex=~/.codex-b
```

Com caminho, só as homes informadas são usadas. Sem caminho, o Claude Code usa `$CLAUDE_CONFIG_DIR` ou `~/.claude`, e o Codex usa `$CODEX_HOME` ou `~/.codex`. As pastas precisam ficar dentro da pasta pessoal. As skills do Codex ficam em `~/.agents/skills`, compartilhadas por todas as homes dele. Rode o setup sem `sudo`; com `sudo` ele é recusado, porque instalaria na pasta do root.

| Alvo | Instala |
|---|---|
| `all` | Conteúdo para Pi, Claude Code, Codex, Antigravity, OpenCode e Copilot |
| `full` | Claude Code e Codex completos, mais agentes e instruções do Pi, com limpeza do legado |
| `pi` | Skills em `~/.pi/agent/skills`, instruções em `~/.pi/agent/AGENTS.md` e perfis da extensão em `~/.pi/agent/agents` |
| `claude` | Skills em `~/.claude/skills` |
| `codex` | Skills em `~/.agents/skills` |
| `agy` | Skills em `~/.gemini/antigravity/skills` |
| `opencode` | Skills em `~/.config/opencode/skills` |
| `copilot` | Skills em `~/.copilot/skills` |
| `claude-full` ou `--claude` | `claude` + agentes Markdown e `~/.claude/CLAUDE.md` |
| `codex-full` ou `--codex` | `codex` + agentes TOML e `~/.codex/AGENTS.md` |

Sem alvo, `--install` em terminal pergunta os alvos e depois o conteúdo (tudo, só skills ou só agentes e instruções; Enter escolhe tudo). Com um alvo que tenha agentes, pergunta apenas o conteúdo; `--skills` ou `--agents` dispensam a pergunta, e alvos só de skills (`claude`, `codex`, `agy`, `opencode`, `copilot`) são avisados e ignorados com `--agents`. Com `--yes`, `--force` ou entrada que não seja terminal não há perguntas: com alvo instala tudo e sem alvo mostra o uso. `--list` e `--backup` não perguntam o conteúdo, e `--backup` não aceita `--skills` nem `--agents`. A limpeza do legado de `full` só ocorre com conteúdo tudo. Pi core reconhece skills no formato Agent Skills e instruções em `AGENTS.md`, mas não oferece perfis de subagente. Os dotfiles já referenciam a extensão de usuário [zion-subagents](https://github.com/ze-fernando/zion-subagents); `--pi` instala os seis perfis no formato Markdown YAML dela, em `~/.pi/agent/agents` (ou `$PI_CODING_AGENT_DIR/agents`), sem instalar a extensão. O bloco Zion é atualizado em `~/.pi/agent/AGENTS.md` (ou `$PI_CODING_AGENT_DIR/AGENTS.md`), preservando instruções pessoais e blocos ai-memory.

O que acontece na instalação

1. No `full`, remove as instalações antigas do ai-docs e do AI Forge. Nas pastas de skills dos alvos escolhidos, remove links simbólicos de terceiros e move pastas e arquivos reais para `<nome>.backup-<data>`. Preserva `ai-memory-*`, `herdr-board`, `synced`, `impeccable`, itens iniciados por ponto e entradas `*.backup-*`. Os alvos do Codex atualizam `~/.agents/skills`, que é compartilhada com outros runtimes.
2. Cria os links das skills Zion e, nos alvos completos, dos perfis de agente nativos.
3. Nos alvos completos, atualiza o bloco de instruções do Zion no arquivo local de cada runtime. As instruções pessoais e os blocos do ai-memory são preservados. Rode o setup novamente para atualizar a cópia das regras após mudanças no checkout.

O instalador não baixa conteúdo externo nem instala ou configura runtimes e ferramentas. Os destinos são validados contra o `$HOME` real. Rode os testes com `sh tests/setup.test.sh`. Para abrir os agentes com o ai-memory, veja [Ferramentas e memória](docs/agent-tools.md).

## Créditos

As skills `zion-*` foram escritas do zero, tendo como referência de ideias os projetos listados em `docs/skills.md`.

## Licença

Veja `LICENSE`.
