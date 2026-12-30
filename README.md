# MyMoney — app iOS nativo (SwiftUI + SwiftData)

Controle financeiro inteligente: dashboard, receitas e despesas, gráficos e
relatórios, metas, orçamentos, lembretes de contas, categorias personalizadas,
cadastro/login e dados salvos permanentemente no aparelho (SwiftData), separados
por usuário.

## Requisitos

- Um **Mac** com **Xcode 16 ou mais novo** (grátis na Mac App Store).
- iPhone com **iOS 17 ou mais novo** (ou o simulador do Xcode).
- Não dá para compilar app iOS no Windows/Linux nem direto no iPhone:
  a Apple exige o Xcode rodando num Mac.

## Como abrir e rodar

1. Descompacte o `MyMoney-iOS.zip`.
2. Abra o arquivo **`MyMoney.xcodeproj`** no Xcode (duplo clique).
3. No topo do Xcode, escolha o destino: um simulador de iPhone
   (ex.: "iPhone 16") ou o seu iPhone conectado por cabo/Wi-Fi.
4. Para rodar no **seu iPhone**: selecione o projeto `MyMoney` na lateral →
   aba **Signing & Capabilities** → em **Team**, escolha seu Apple ID
   (pode ser a conta gratuita; se não aparecer, adicione em
   Xcode → Settings → Accounts). Na primeira vez, o iPhone pede para
   confiar no desenvolvedor em Ajustes → Geral → VPN e Gerenciamento
   de Dispositivo.
5. Aperte **▶ (Run)** ou `Cmd + R`. O app instala e abre.
6. Crie sua conta na primeira tela (nome, e-mail e senha). Os dados ficam
   salvos no aparelho e continuam lá ao fechar e abrir o app.

> Com Apple ID gratuito, o app instalado expira em 7 dias e precisa ser
> reinstalado pelo Xcode. Isso é limitação da Apple, não do projeto.

## Estrutura do projeto

```
MyMoney.xcodeproj/          projeto do Xcode
MyMoney/
  MyMoneyApp.swift          entrada do app, TabView principal
  Models/Models.swift       UserAccount, Transaction, FinCategory, Goal, Budget, Bill (SwiftData)
  Services/AuthService.swift        cadastro/login local, senha com hash SHA-256 + salt
  Services/NotificationService.swift lembretes locais (UserNotifications)
  Views/
    AuthView.swift          login e cadastro
    DashboardView.swift     saldo, resumo do mês, últimas movimentações
    TransactionsView.swift  histórico, busca, filtro, criar/editar/excluir
    ChartsView.swift        gráficos (Swift Charts): categorias, ganhos x despesas, evolução
    GoalsView.swift         metas com progresso, prazo e prioridade
    BudgetsView.swift       limite mensal por categoria
    BillsView.swift         contas a pagar com lembrete
    SettingsView.swift      conta, ocultar valores, categorias personalizadas
    Components.swift        cores, formatação em R$, componentes reutilizáveis
  Assets.xcassets/          ícone do app e cor de destaque
```

## Como os dados funcionam

- Banco de dados local com **SwiftData** (SQLite por baixo), persistente.
- Cada registro guarda o e-mail do dono; cada usuário só vê os próprios dados.
- Senha nunca é salva em texto puro: guarda só o hash SHA-256 com salt.
- A sessão fica salva: ao reabrir o app, você continua logado.
- Lembretes são notificações locais do iOS (contas às 9h do vencimento,
  metas semanalmente). O app pede permissão na primeira abertura.

## O que falta para a App Store (honesto)

Este projeto é o app completo e funcional para uso pessoal/teste. Para
publicar na App Store, ainda é preciso:

1. **Conta Apple Developer paga** (US$ 99/ano) — obrigatória para publicar
   e para o app não expirar em 7 dias no seu iPhone.
2. Trocar o **Bundle Identifier** (`br.com.mymoney.app`) por um domínio seu
   e selecionar seu Team em Signing & Capabilities.
3. Ícone final em alta qualidade (o atual é um placeholder gerado),
   capturas de tela, descrição, política de privacidade (URL pública) e
   preencher o App Store Connect.
4. Passar pela revisão da Apple (pode pedir ajustes).
5. Se quiser sincronizar entre aparelhos ou login de verdade na nuvem
   (vários dispositivos, recuperação de senha por e-mail), aí entra um
   backend (ex.: Firebase, Supabase ou CloudKit) — hoje o cadastro é
   local, só neste aparelho.

## Observação

O código foi escrito e revisado, mas **não foi compilado** no ambiente onde
foi gerado (Linux, sem Xcode). Ao abrir no Xcode, se aparecer algum erro de
compilação pontual, ele costuma ser simples de corrigir — me mande a
mensagem do erro que eu ajusto o código.

Build: compilacao na nuvem via GitHub Actions (workflow build-ipa).
Nova tentativa de compilacao.
