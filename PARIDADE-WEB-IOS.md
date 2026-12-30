# Paridade MyMoney web → iOS nativo (Swift/SwiftUI)

Conversão do projeto web (Next.js + Postgres) para o app nativo em SwiftUI +
SwiftData, sem deixar funcionalidade de fora. Servidor virou aparelho:
banco Postgres → SwiftData local, sessão por cookie → sessão local,
dados isolados por conta no próprio iPhone, sem internet.

## Conta e autenticação
| Web | iOS |
|---|---|
| Cadastro nome/e-mail/senha, senha 8–72, e-mail único | `AuthView` + `AuthService.register` — mesmas regras e mensagens |
| Login com bloqueio: 5 erros → 15 min | `AuthService.login` + `failedLogins`/`lockedUntil` no `UserAccount` |
| Sessão de 30 dias (cookie) | Sessão local com data, expira em 30 dias |
| Sair | Ajustes → Sair da conta |
| Editar nome + aparência automática/clara/escura | Ajustes → Sua conta; tema aplicado no app inteiro |
| Trocar senha (atual + nova 8–72) | Ajustes → Trocar senha |
| Excluir conta digitando EXCLUIR (cascade) | Ajustes → Excluir conta e dados; apaga tudo do usuário |

## Categorias
| Web | iOS |
|---|---|
| 13 categorias padrão (9 despesa + 4 receita, cores) | `DefaultCategories` — mesmos nomes/cores; emoji vira SF Symbol |
| Nova categoria (nome ≤40, ícone, cor, tipo) | Ajustes → Nova categoria (grade de SF Symbols + paleta) |
| Excluir categoria mantém movimentações, remove orçamento | Igual: movimentações viram "Sem categoria", orçamento apagado |

## Movimentações e extrato
| Web | iOS |
|---|---|
| Nova/editar: tipo pela categoria, valor pt-BR, descrição opcional (vazia = nome da categoria), data | `TransactionEditorView` + `MoneyParser` (mesma regra do `valor()` do web) |
| Excluir com confirmação | Swipe e editor, com confirmação |
| Extrato: busca, filtro de mês, abas Tudo/Receitas/Despesas, agrupado por dia ("Hoje"), contagem + resultado, limite 300 com aviso | `TransactionsView` — tudo igual |
| Lançamento futuro fora do saldo | Igual: dashboard só conta até hoje |

## Início (dashboard)
| Web | iOS |
|---|---|
| "Olá, {nome}", saldo disponível, ganhos/gastos do mês, totais | `DashboardView` |
| Atalhos Lançar/Análises/Metas/Ajustes | Igual, com navegação real |
| Card do mês: % do ganho gasto, barra vermelha >90%, resultado | Igual |
| Contas chegando (7 dias, atrasadas em vermelho) | Igual |
| Para onde foi (top 4) / Suas metas (2) / Últimas 5 | Igual, com links para as telas |

## Planejar
| Web | iOS |
|---|---|
| Metas: total guardado, prioridade, % , "Meta alcançada!"/"Prazo encerrado"/"cerca de R$ X por mês", atualizar valor, nova meta, excluir | Aba Metas (`GoalsView`) |
| Orçamentos: limite único por categoria (upsert), ainda pode gastar/acima do limite, barra verde/âmbar/vermelha | Mais → Orçamentos (`BudgetsView`) |
| Lembretes: título, valor opcional, data, mensal com próxima data e "Marcar este mês como pago", concluir/reabrir, excluir | Mais → Lembretes e contas (`BillsView`) + notificação local às 9h |
| Exportar lembrete para o calendário (.ics 9h, 30 min, alarme, recorrência mensal) | Botão Calendário gera o mesmo .ics e abre no app Calendário do iOS via compartilhamento |

## Relatórios
| Web | iOS |
|---|---|
| Filtro De/Até + categoria, aplicar | `ChartsView` (padrão: dia 1 do mês até hoje) |
| Receitas/Despesas/Resultado do período | Igual |
| Donut "Para onde vai o dinheiro" + legenda valor/% | Swift Charts, igual |
| Barras ganhos x despesas (6 meses) | Igual |
| Evolução do saldo (6 meses) + "Ver valores" | Igual |

## Sem equivalente local (substitutos)
- **Banco/servidor (Postgres, `/saude`, manifest PWA, ícone web)**: não existem
  no app nativo — dados ficam no aparelho (SwiftData), ícone é o do app iOS.
- **Senha com bcrypt no servidor** → hash SHA-256 com salt no aparelho.
- **Tema claro do web** não é o padrão: o app mantém o design escuro
  profissional; clara/automática são opções em Ajustes, como no web.
- **Emoji das categorias** → SF Symbols (padrão profissional do app).
- Extras do iOS mantidos: ocultar valores, observação na movimentação,
  notificações locais de contas e metas, haptics.

## Instalador
`.github/workflows/build-ipa.yml` compila sem assinatura no runner macOS
(push na `main` ou manual), publica o `MyMoney.ipa` como artifact e como
asset de uma GitHub Release (`build-<número>`), para baixar direto e
instalar via AltStore/Sideloadly com Apple ID gratuito (renova a cada 7 dias).
