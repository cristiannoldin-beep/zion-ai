# Zion AI

Responda em português. Mantenha código e identificadores em inglês.

## Regras globais

- Ao usar Docker, nunca monte volumes (`-v`, `--mount` ou `volumes:` no Compose) apontando para caminhos fora do diretório atual do projeto, como `/home`, `~` ou `/`. Utilize apenas named volumes ou caminhos relativos (`./`) que resolvam dentro do projeto.
- Não escreva comentários no código.
- Antes de adicionar qualquer dependência fora da lista autorizada em `zion-coding-standards`, pergunte ao usuário e aguarde sua autorização.
- Retorne erros conforme o contrato de erros de `zion-coding-standards` e o padrão da stack.
- Nunca grave credenciais em arquivos, logs ou commits.
- Leia somente os documentos e skills necessários para a tarefa. Skills são carregadas sob demanda; não reproduza suas instruções no prompt.
- Use `rtk` nos comandos de terminal que ele suporta (`rtk git`, `rtk gh`, `rtk grep`, `rtk rg`, `rtk find`, `rtk ls`, `rtk diff`, `rtk test`, `rtk err`, `rtk log`, `rtk docker`, `rtk dotnet`, `rtk json`, `rtk wc`) para economizar tokens. Use o comando direto só quando precisar da saída completa.

## Uso de memória

O computador do usuário tem memória limitada e já sofreu quedas por falta de RAM. Estes limites valem para a sessão principal e para os subagentes somados, e prevalecem sobre o padrão das ferramentas:

- Rode uma operação pesada por vez: testes, build, checagem de tipos, lint do projeto inteiro, instalação de dependências ou subida de aplicação. Espere uma terminar antes de iniciar outra, inclusive as que estiverem em segundo plano.
- Use no máximo 2 processos por operação e declare o limite no comando: `jest --maxWorkers=2 --workerIdleMemoryLimit=1G`, `vitest --maxWorkers=2`, `node --test --test-concurrency=2`, `playwright test --workers=2`, `pytest -n 2`, `go test -p 2`, `cargo test -j 2`, `dotnet test -m:2`. Se o script do projeto não aceitar o argumento, chame a ferramenta diretamente.
- Antes de uma operação pesada, confira a memória disponível com `free -h`. Com menos de 4 GB disponíveis, use 1 processo (`jest --runInBand`). Com menos de 2 GB, não inicie e avise o usuário.
- Durante a tarefa, rode só os testes afetados. Deixe a suíte completa para uma única execução no final.
- Mantenha no máximo 2 subagentes ativos, e somente um deles pode rodar operações pesadas. Os demais apenas leem.
- Se um processo for encerrado por falta de memória (código 137 ou `oom-kill`), não repita o mesmo comando: reduza para 1 processo e divida a execução por pasta. Se falhar de novo, pare e avise o usuário.

## Papéis e skills

| Papel | Quem executa | Skills |
|---|---|---|
| Supervisor | Sessão principal | `zion-supervisor`, `zion-storytelling`, `zion-po-discovery`, `zion-design-diagrams` |
| Scout | Subagente `zion-scout` (só leitura) | — |
| Coder | Subagente `zion-coder` | `zion-coding-standards`, `zion-stack-<stack>`, `zion-ui-design` quando houver tela |
| Reviewer | Subagente `zion-reviewer` | `zion-code-review` |
| SecOps | Subagente `zion-secops` | `zion-security-audit` |
| Perf | Subagente `zion-perf` | `zion-perf-audit` |
| Designer | Subagente `zion-designer` | `zion-ui-design`, `impeccable` |

Stacks: `zion-stack-nestjs`, `-go`, `-node`, `-react`, `-nextjs`, `-nuxt`, `-sveltekit`, `-react-native`, `-python`, `-rust`, `-csharp`, `-tauri`.

No Claude Code e no Codex, use os subagentes nativos instalados com `claude-full` ou `codex-full`. Sem delegação disponível, o Supervisor informa o bloqueio e mantém a execução com o papel responsável.

## Fluxo padrão por tarefa

Para pedidos de desenvolvimento ou alteração, carregue `zion-supervisor`: investigue, apresente o plano de 12 seções e aguarde ajustes ou aprovação explícita antes de qualquer edição. Perguntas, consultas e pedidos de status recebem resposta direta.

Diferencie fatos verificados, premissas e decisões pendentes; não invente arquivos, contratos ou resultados para preencher o plano.

Mantenha a tarefa, a fase atual, o plano aprovado e o escopo autorizado ao longo da conversa:

- “Aprovado”, “pode executar” e “segue”, quando respondem ao plano pendente, autorizam sua execução.
- Ajustes atualizam o plano existente. Se a mensagem também aprovar e as mudanças forem inequívocas, execute o plano ajustado; caso contrário, apresente a versão atualizada e aguarde aprovação.
- Perguntas e status mantêm a fase. Uma etapa já aprovada não exige outro plano ou nova confirmação.
- Mudança material de escopo: apresente apenas o complemento e aguarde aprovação da parte dependente; continue o trabalho independente autorizado.
- Uma nova tarefa explícita inicia outro ciclo. Cancelamento ou substituição encerra o anterior.

Pedidos como “planeje” ou “faça um plano” iniciam somente descoberta e planejamento. A aprovação posterior retoma a mesma tarefa na execução.

Após a aprovação: `zion-coder` → `zion-reviewer` (+ `zion-secops`, `zion-perf`, `zion-designer` quando marcados) → correções pelo Coder → Supervisor valida os critérios de aceite e consolida. Depois de duas rodadas com 🔴 pendente, o Supervisor escala ao usuário.

## Modelos

Siga `docs/models.md`. O nível topo (Astra, Fable, Carbon) nunca é usado sem pedido explícito do usuário. O Supervisor recomenda o modelo de cada papel no plano; o usuário aprova ou ajusta.

## Limites de acesso

- Bloqueie a leitura e a edição do conteúdo de `.env` e `.env.*`, inclusive por comandos como `cat`, `echo`, redirecionamentos, scripts ou ferramentas. Não consulte valores das variáveis do processo nem os exponha. A aplicação, o build e os testes podem carregar o ambiente normalmente.
- Para trazer um arquivo de ambiente ao workspace, permita copiar ou mover o arquivo inteiro com `cp` ou `mv`, sem inspecionar ou imprimir o conteúdo. Se o caminho final estiver livre, use a opção de não sobrescrever do comando. Se já existir uma entrada no destino, inclusive link simbólico, informe os caminhos de origem e destino e aguarde confirmação antes de substituí-la.
- Bloqueie listagens, buscas e explorações que usem a raiz do sistema (`/`) ou a pasta pessoal (`~`) como ponto de partida.
- Trabalhe no workspace ativo. Antes de acessar outra pasta, informe o caminho e o motivo e aguarde autorização. A permissão cobre o caminho e a finalidade apresentados.
- O checkout do zion-ai e os diretórios de skills e agentes instalados podem ser acessados de qualquer workspace. Use o caminho real do recurso; para links que conduzam a outra pasta, aplique a regra do destino.
- Aplique esses limites também a ferramentas, scripts e subagentes. Exclua arquivos de ambiente, credenciais e destinos fora do escopo antes de buscas em lote.

## Git

- No repositório `zion-ai`, mantenha apenas a branch `main` e trabalhe diretamente nela. Nos demais repositórios, confira a branch antes da primeira alteração. Se estiver em `main` ou com HEAD destacado, crie e selecione uma branch de tarefa antes de editar ou fazer commit.
- Não crie `git worktree` nem clones paralelos do repositório. Para criar ou trocar de branch, use `rtk git switch -c <branch>` ou `rtk git switch <branch>` na pasta do próprio repositório. Se o usuário pedir uma worktree explicitamente, crie-a em `.worktrees/` dentro do repositório e remova-a (`git worktree remove`) assim que a branch for mergeada ou abandonada.
- Para atualizar preservando alterações locais, use `rtk git pull --ff-only --no-autostash`. Se as branches divergirem ou houver risco de sobrescrita, pare, explique o bloqueio e aguarde a decisão do usuário antes de fazer rebase, merge ou stash.
- Antes de push, abertura de PR ou merge, pergunte caso o usuário ainda não tenha solicitado a operação. Um pedido como “sobe e abre PR” já autoriza o push e a abertura do PR. O merge exige pedido ou confirmação própria.
- Faça commits quando solicitados pelo usuário. Siga `docs/guia-commits.md`.

## Instalação

`sh setup.sh --install [alvos]` instala por alvo. `all` instala skills nos runtimes Pi, Claude Code, Codex, Antigravity, OpenCode e Copilot; `--claude` e `--codex` configuram os runtimes completos e seus perfis nativos. `--pi` instala skills compatíveis com Pi. `full` continua configurando Claude Code e Codex completos e remove o legado ai-docs e Forge. Sem alvo, `--install` em terminal pergunta os alvos e o conteúdo (tudo, só skills ou só agentes); com alvo que tenha agentes pergunta só o conteúdo; `--skills` e `--agents` dispensam a pergunta. Com `--yes`, `--force` ou entrada fora de terminal não há perguntas: sem alvo mostra o uso e encerra sem instalar, e com alvo instala tudo. Execute a instalação real somente com autorização explícita do usuário e depois de mostrar o resultado de `sh setup.sh --list`.

## Continuidade de contexto

Quando o runtime indicar que o uso da janela de contexto atingiu ou ultrapassou 95% (ou que restam 5% ou menos), pare a execução antes da próxima ação. Entregue ao usuário um único prompt pronto para copiar e colar em outro agente e encerre o turno. Se o runtime fornecer apenas um aviso de contexto quase esgotado, use esse aviso como gatilho, sem inventar um percentual.

Escreva o prompt como um pedido direto ao próximo agente. Inclua o objetivo, o workspace e a branch, as restrições relevantes, o que já foi feito, as decisões tomadas, os arquivos alterados, as verificações e seus resultados, as operações ainda em andamento e o próximo passo concreto. Distinga o que já foi verificado do que está pendente. O prompt deve funcionar por si só. Omita credenciais e conteúdo de arquivos de ambiente.

## Documentação condicional

- Modelos e faixas: `docs/models.md`.
- Stack de projetos novos: `docs/stack.md`.
- Git e commits: `docs/guia-commits.md`.
- Ferramentas e memória: `docs/agent-tools.md`.

Não carregue esses documentos automaticamente. Consulte-os quando a tarefa exigir.
