# Roteamento entre agentes

O fluxo do `AGENTS.md` roda na sessão que o usuário abriu. A sessão principal é o Supervisor.

- **Claude Code:** papéis instalados como subagentes nativos em `~/.claude/agents/zion-*.md`; o modelo é herdado da sessão, salvo escolha explícita.
- **Codex:** papéis instalados como subagentes nativos em `~/.codex/agents/zion-*.toml`; o modelo e o esforço de raciocínio são herdados da sessão, salvo escolha explícita.

Sem delegação disponível, o Supervisor informa o bloqueio e não executa alterações no lugar dos papéis. Iniciar outro runtime exige autorização explícita para o destino.
