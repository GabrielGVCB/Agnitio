# ADR 0006: Entrega Contínua, Releases Semânticas e Rollback

## Contexto

Até aqui o repositório tinha apenas integração contínua (`ci.yml`): build, testes, ArchUnit e validação do Compose em cada PR e em cada push na `main`. Não existia:

- **versão**: nenhuma tag ou Release, então não havia como dizer "o que está em produção";
- **baseline**: nenhum registro imutável dos artefatos entregues;
- **aprovação de produção**: nenhum controle sobre quem libera uma versão, nem quando;
- **rollback**: nenhuma forma de voltar para uma versão anterior sem mexer no código.

Sem isso também não há rastreabilidade de ponta a ponta (Issue → PR → revisão → CI → Release → aprovação).

## Decisão

1. **Baseline contínua, gerada pelo pipeline.** O `cd.yml` é disparado pelo término com sucesso do `CI Pipeline` em um push na `main` (`workflow_run`). Assim, só código que já passou no CI vira candidato a Release.

2. **Versão semântica a partir de Conventional Commits** (`scripts/ci/next-version.sh`), considerando os commits desde a última tag `vX.Y.Z`:

   | Commits desde a última Release | Incremento |
   |---|---|
   | `tipo!:` ou `BREAKING CHANGE` | major |
   | `feat:` | minor |
   | `fix:` | patch |
   | só `docs`, `chore`, `test`, `refactor`, `ci`... | nenhuma Release |

   A primeira Release do repositório é a `v1.0.0`, que marca o roteiro inicial (fases 1 a 6) como concluído.

3. **Artefatos da Release**: os JARs executáveis da `photo-api` e do `image-worker`, anexados à Release. O rollback reaproveita exatamente esses arquivos, sem recompilar.

4. **Environment `production` com aprovação manual.** O job de deploy usa o environment `production`, configurado no GitHub com *required reviewers*. A tag e a Release só são criadas **depois** da aprovação e do deploy bem-sucedido, então toda Release corresponde a algo que de fato foi para produção, e o histórico de deployments registra quem aprovou e quando.

5. **Deploy simulado e isolado em um script.** O Agnitio ainda não tem hospedagem. O `scripts/ci/deploy-production.sh` valida os artefatos, registra os checksums SHA-256 e publica a versão implantada no resumo da execução. O CD e o rollback usam o mesmo script; quando houver hospedagem real, só ele muda.

6. **Rollback como reimplantação de uma Release existente** (`rollback.yml`, `workflow_dispatch` com o input `tag`). O workflow valida a tag, pede aprovação no environment `production`, reimplanta os artefatos daquela Release e a marca como **Latest**. Ele **não altera a `main`**: a correção definitiva do código segue o fluxo normal (Issue → branch → PR → CI → nova Release), por `git revert` ou por um `fix`.

7. **Uma mudança de produção por vez.** O CD e o rollback compartilham o grupo de concorrência `production`, sem cancelamento.

8. **Itens de configuração de apoio**: `CODEOWNERS` (revisor solicitado automaticamente, com destaque para `.github/` e `scripts/ci/`), templates de Issue (mudança, defeito e incidente) e template de PR com `Closes #`.

## Consequências

- **Positivas**:
  - Toda Release é rastreável até o commit, o PR, a execução do CI e a aprovação de produção.
  - O rollback leva minutos, não depende de compilar de novo e não reescreve o histórico.
  - O número da versão comunica o tipo de mudança, sem decisão manual.
- **Negativas / Riscos**:
  - A versão depende da disciplina nos títulos de commit e de PR. Um `feat` escrito fora do padrão não gera Release.
  - Depois de um rollback, a `main` continua com o código defeituoso até a correção ser mergeada. O próximo merge com `feat`/`fix` gera uma Release nova a partir da `main`, então a correção precisa entrar antes de qualquer outra mudança.
  - O deploy é simulado. A aprovação e o registro são reais, mas não existe ambiente rodando a versão.
- **Configuração manual necessária** (fora do repositório): criar o environment `production` em *Settings → Environments* com *Required reviewers*. As permissões de escrita do `GITHUB_TOKEN` são declaradas por job nos próprios workflows (`contents: write` só nos jobs de deploy).
