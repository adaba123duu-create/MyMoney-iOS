# MyMoney no iPhone sem Mac — opção grátis

## Passo 1 — Compilar na nuvem (GitHub, grátis)
1. Crie uma conta em github.com (se ainda não tiver).
2. Crie um repositório novo chamado `MyMoney-iOS` (pode ser privado).
3. Extraia o zip e envie o CONTEÚDO da pasta `MyMoney-iOS` para o repositório (botão "uploading an existing file" — arraste os arquivos e pastas de dentro dela, incluindo a pasta `.github`). A pasta `.github` precisa ficar na raiz do repositório; se você enviar a pasta `MyMoney-iOS` inteira como uma pasta dentro do repositório, o GitHub não enxerga o workflow e a aba Actions fica vazia.
4. No repositório, abra a aba **Actions** → **Build MyMoney IPA** → **Run workflow**.
5. Quando terminar (alguns minutos), baixe o instalador direto na aba **Releases** do repositório (release `build-<número>`, arquivo `MyMoney.ipa`). Também fica disponível como artefato **MyMoney-ipa** na execução do Actions.

## Passo 2 — Instalar no iPhone pelo Windows (AltStore, grátis)
1. No PC Windows, instale o iTunes e o iCloud (versões do site da Apple, não da Microsoft Store).
2. Baixe o AltServer em altstore.io e instale.
3. Conecte o iPhone no cabo, abra o AltServer na bandeja do Windows → **Install AltStore** → escolha seu iPhone → entre com seu Apple ID.
4. No iPhone: Ajustes → Geral → VPN e Gerenciamento de Dispositivo → confie no seu Apple ID.
5. Abra o AltStore no iPhone → **My Apps** → **+** → escolha o `MyMoney.ipa`.
6. Pronto: o MyMoney aparece na tela inicial como app de verdade.

## Importante
- Com Apple ID gratuito, o app **expira em 7 dias**. Para renovar: abra o AltStore no iPhone com o PC ligado na mesma rede Wi-Fi e toque em **Refresh All** (ou reinstale o .ipa). Seus dados NÃO são apagados na renovação.
- Limite de 3 apps instalados assim por Apple ID.
- Se a compilação no GitHub der erro, copie a mensagem de erro da aba Actions e mande para o Muse corrigir o código.
