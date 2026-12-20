---
name: zion-stack-node
description: Padrões Zion para JavaScript/TypeScript em Node com bun — bots, scripts e serviços sem framework. Usar com zion-coding-standards quando o código JS não for NestJS nem frontend.
---

# Node/JS (bots e scripts)

Base: `zion-coding-standards`. Prefira TypeScript strict. bun como gerenciador e runtime.

## Estrutura
```text
src/
├── modules/<domain>/
│   ├── <domain>.handler.ts     comando, evento ou rota
│   ├── <domain>.service.ts     factory que recebe dependências
│   ├── <domain>.schema.ts      Zod de entrada e saída
│   └── <domain>.errors.ts
├── core/ (errors, logger Pino, config validada com Zod, clientes externos)
└── main.ts
```

## Regras
- Services como funções fábrica com dependências injetadas: `createUserService({ userRepository })`.
- Handler valida com Zod, chama o service, serializa a saída.
- Erros estendem `AppError` em `core/errors`.
- Logger Pino; config validada no boot e falha imediata se faltar variável.
- Promises sempre aguardadas; fire-and-forget só com log deliberado.
- `numeric` e `bigint` do PostgreSQL chegam como string pelo driver `pg`: converta na fronteira com Zod (`z.coerce.number()` ou decimal), senão `total + valor` concatena texto.
- Containers rodam em UTC. Dia, mês e prazo de negócio são calculados com fuso explícito (ex.: `America/Sao_Paulo`), nunca com `new Date()` puro, que erra o dia perto da meia-noite.
- Imagem `node:*-slim` não traz `curl`: healthcheck do orquestrador com `curl` falha e derruba o deploy. Instale `curl` no estágio final ou faça o healthcheck em Node.
- Testes com Vitest ou `bun test`, cobertura 100%.
