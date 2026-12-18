# CorridaCheck

Assistente Android (Flutter + Kotlin) para avaliar ofertas do Uber Driver com base em valor, distância, tempo e custo de combustível. Processamento 100% local.

## O que foi implementado (MVP)

- **Flutter/Dart**: UI tema escuro (telas: Início, Configurações, Histórico), modelos, cálculos e persistência.
- **Cálculos**: custo de combustível, lucro após combustível, R$/km bruto e líquido, lucro/hora. Marca cálculo como **parcial** quando faltam dados (não inventa valores).
- **Classificação**: verde/amarelo/vermelho com limites **configuráveis** (mín. R$/km e mín. R$/hora). Amarelo = próximo do limite (>= 80%).
- **Configurações**: preço da gasolina, km/L, mínimos por km/hora, tempo da janela (5–10s). Salvas em `SharedPreferences`.
- **Histórico**: últimas ofertas analisadas em SQLite (limitado a 200 registros).
- **Nativo Kotlin**:
  - `MainActivity`: MethodChannel/EventChannel, pedidos de permissão, fluxo oficial de captura (`MediaProjection.createScreenCaptureIntent()`).
  - `MonitoringService`: Foreground Service (tipo `mediaProjection`) com notificação obrigatória, captura de tela via `MediaProjection` + `VirtualDisplay` + `ImageReader`.
  - `TextRecognizer` (ML Kit on-device) + `OfferParser` (extração heurística de R$, km, min).
  - `OfferAnalyzer`: mesmos cálculos no lado nativo para alimentar o overlay.
  - `OverlayController`: janela flutuante (TYPE_APPLICATION_OVERLAY), pequena, topo da tela, cor por classificação, fechar/minimizar, some sozinha em 5–10s, não foca/não bloqueia o Uber.

## Como funciona (fluxo)

1. Usuário abre o app, configura veículo e limites.
2. Toque em "Iniciar monitoramento": app pede notificação (Android 13+) se necessário, depois permissão de sobreposição (abre Configurações do sistema), depois solicita autorização de captura de tela (diálogo do sistema).
3. Um Foreground Service sobe (notificação visível, obrigatória) e captura frames em baixa frequência.
4. A cada ~2,5s captura 1 frame em resolução reduzida (largura máx. 720px) e recorta a região superior (65%). O frame é descartado se não houver captura pendente.
5. ML Kit (on-device) extrai texto; heurística só analisa se parecer oferta (tem R$ e km/min) e se a tela mudou (assinatura).
6. Calcula rentabilidade e mostra overlay por 5–10s. Também envia a análise ao Flutter para salvar no histórico.
7. Ao parar (botão no app ou na notificação) a sessão de `MediaProjection` é encerrada e recursos são liberados.

## Permissões (e por quê)

- `SYSTEM_ALERT_WINDOW`: exibir a janela flutuante sobre o Uber Driver. Concedida manualmente pelo usuário nas Configurações do sistema.
- `FOREGROUND_SERVICE` + `FOREGROUND_SERVICE_MEDIA_PROJECTION`: manter o monitoramento ativo em segundo plano de forma transparente (notificação obrigatória).
- `POST_NOTIFICATIONS` (Android 13+): exibir a notificação do serviço em primeiro plano.
- Consentimento de captura de tela: solicitado a cada início pelo diálogo oficial do Android (`MediaProjection`). Pode ser negado.

Nenhuma captura/texto é enviado para servidores. O app não clica/aceita/recusa nada no Uber.

## Economia de bateria/memória (medidas aplicadas)

- intervalo de captura: **2,5s** (não contínuo). Debounce extra de 4s entre análises.
- resolução reduzida (máx. 720px de largura) e recorte da região superior da tela.
- `ImageReader` com buffer pequeno (2) e frames descartados quando não há captura pendente.
- OCR só roda quando a assinatura do texto mudou e quando parece oferta.
- processamento fora da main thread do OCR (callback do ML Kit); serviço em foreground único.
- bitmaps reciclados imediatamente após OCR; sem armazenamento de capturas.
- histórico limitado a 200 registros.

**Limitações/compromissos (honestos):** não há "consumo zero". A captura + OCR consome bateria; aumentar a frequência melhora rapidez mas gasta mais. A taxa de 2,5s é um compromisso. O OCR pode falhar dependendo da fonte/contraste/layout da oferta do Uber — nesses casos o app mostra "não foi possível analisar" e não inventa valores. O parsing é heurístico e deve ser validado com ofertas reais.

## Como compilar (em máquina com Flutter + Android SDK)

> Este projeto foi gerado neste ambiente sem Flutter/SDK instalados; **não foi compilado aqui**.

1. Instale Flutter (3.22+) e Android SDK (API 34).
2. Na pasta do projeto:
   ```bash
   cd CorridaCheck
   flutter pub get
   flutter run            # dispositivo/emulador Android
   # ou
   flutter build apk --release
   ```
3. Se `local.properties` não existir, o Flutter gera ao rodar `flutter pub get`/`flutter run` (ou crie com `flutter.sdk=...` e `sdk.dir=...`).

## Estrutura

```
lib/
  main.dart
  models/ (vehicle_settings, ride_offer, ride_analysis)
  services/ (calculator_service, settings_service, history_service, platform_service)
  screens/ (home_screen, settings_screen, history_screen)
  widgets/ (status_card)
android/app/src/main/kotlin/com/corridacheck/app/
  MainActivity.kt
  services/ (MonitoringService.kt, OfferAnalyzer.kt)
  overlay/ (OverlayController.kt)
  ocr/ (TextRecognizer.kt, OfferParser.kt)
```

## Testes recomendados (manual, com oferta real)

- Confirmar que a permissão de sobreposição e a captura são solicitadas pelo fluxo do sistema.
- Com Uber Driver aberto, verificar se o overlay aparece só quando há oferta e some após 5–10s.
- Validar valores lidos pelo OCR vs. tela real (pode exigir ajuste de parsing/ROI).
- Medir bateria com uso prolongado (Android Battery Historian / indicador do sistema).
- Testar em Android 10, 13 e 14+ (permissão de notificação e tipo de foreground service).
