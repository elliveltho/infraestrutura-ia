# Controles de Segurança — Zero Trust & Zero-Leak

Este documento consolida os controles técnicos e procedimentais que protegem a infraestrutura local de IA multi-agente contra exposição de rede, uso não autorizado, exfiltração de dados e vazamento de segredos.

## 1. Bind Exclusivo em Loopback (`127.0.0.1`)

O gateway local **OmniRoute** deve escutar exclusivamente na interface de loopback:

- **Permitido**: `127.0.0.1:<GATEWAY_PORT>` (ou `::1` quando IPv6 local for explicitamente padronizado).
- **Proibido**: `0.0.0.0:<GATEWAY_PORT>`, `[::]:<GATEWAY_PORT>` ou qualquer endereço de interface LAN, Wi-Fi, VPN ou IP público.

### Racional de Segurança

Publicar um gateway de IA em interfaces não-loopback amplia imediatamente a superfície de ataque para movimentação lateral na rede local, abuso de quota de inferência e interceptação de tráfego caso não exista camada TLS mútua e firewall estrito.

### Verificação Determinística

O script [scripts/Test-AiGatewayBaseline.ps1](../scripts/Test-AiGatewayBaseline.ps1) audita o socket em escuta (via `Get-NetTCPConnection`, quando disponível no host) e falha caso detecte qualquer bind fora do endereço de loopback esperado.

## 2. Autenticação Obrigatória (`HTTP 401` sem Chave)

Mesmo em loopback, a arquitetura **não confia implicitamente** em processos locais (*Zero Trust*):

- Toda requisição ao gateway exige credencial válida referenciada pela variável de ambiente `OMNIROUTE_API_KEY`.
- Chamadas sem cabeçalho de autenticação, com token vazio ou com credencial inválida devem ser rejeitadas com **`HTTP 401 Unauthorized`** (ou `HTTP 403 Forbidden` quando autenticada sem autorização para a rota).
- O segredo do provedor externo (`NVIDIA_NIM_API_KEY`) fica isolado no processo do gateway e jamais é exposto aos subagentes.
- É proibido manter rotas de diagnóstico que retornem variáveis de ambiente, chaves mascaradas parcialmente ou detalhes internos do host.

## 3. Prevenção de Exfiltração

Para mitigar riscos de exfiltração acidental ou por *prompt injection*:

1. **Allowlist de provedores**: o gateway encaminha requisições apenas para endpoints explicitamente configurados (como `<NVIDIA_NIM_BASE_URL>`).
2. **Restrição de ferramentas por agente**: agentes de análise e documentação não recebem acesso irrestrito de escrita ou envio externo.
3. **Aprovação humana para egress/escrita crítica**: qualquer escrita em nuvem, tenants externos ou publicação de artefatos segue o **Nível 3** de [GOVERNANCA-E-AUTONOMIA.md](GOVERNANCA-E-AUTONOMIA.md).
4. **Sanitização prévia de contexto**: arquivos sensíveis (`.env`, chaves privadas, dumps, configurações locais não sanitizadas) são excluídos do fluxo e bloqueados via `.gitignore`.
5. **Segregação de dados**: nunca misturar contexto de diferentes clientes, projetos ou ambientes na mesma sessão de inferência.

## 4. Redação de Tokens e Dados Sensíveis em Logs

Todos os logs gerados pelo gateway e por scripts de auditoria devem aplicar redação automática (*log redaction*):

- Remover ou substituir por `[REDACTED]` qualquer valor em cabeçalhos `Authorization`, `Proxy-Authorization`, `x-api-key`, `Cookie` e `Set-Cookie`.
- Aplicar redação por padrão para strings semelhantes a tokens Bearer, chaves de API e parâmetros de query sensíveis (`api_key`, `token`, `secret`, `password`).
- Nunca imprimir o conteúdo de `$env:OMNIROUTE_API_KEY` ou `$env:NVIDIA_NIM_API_KEY`, nem mesmo em mensagens de erro, stack traces ou modo `-Verbose`.
- Preferir mensagens de diagnóstico estruturadas indicando apenas o estado (`PASS`, `FAIL`, `SKIP`) e o código HTTP observado.

## 5. Pipeline Contínuo de Detecção de Segredos (Gitleaks)

O repositório adota varredura contínua automatizada em [.github/workflows/gitleaks.yml](../.github/workflows/gitleaks.yml):

- **Versão fixada**: `gitleaks v8.24.2`, reduzindo variabilidade entre execuções.
- **Histórico completo**: `actions/checkout@v4` com `fetch-depth: 0`.
- **Cobertura dupla**:
  1. `gitleaks git --redact --verbose --no-banner` — inspeciona todo o histórico de commits.
  2. `gitleaks dir --redact --verbose --no-banner` — inspeciona o estado atual da árvore de trabalho.
- **Redação nativa**: a flag `--redact` impede que eventual segredo detectado apareça em texto claro nos logs do CI.
- **Gatilhos**: `push` na `main`, `pull_request` para a `main` e disparo manual (`workflow_dispatch`).

> [!CAUTION]
> Se um segredo real for commitado acidentalmente, removê-lo em um novo commit **não** é suficiente. Revogue e rotacione a credencial imediatamente no provedor emissor e, somente após isso, execute a remediação de histórico Git conforme política de resposta a incidentes.

## 6. Checklist Rápido de Hardening

- [ ] Gateway vinculado exclusivamente a `127.0.0.1:<GATEWAY_PORT>` (ou `::1`).
- [ ] Chamada HTTP sem chave retorna `HTTP 401` ou `HTTP 403`.
- [ ] `OMNIROUTE_API_KEY` e `NVIDIA_NIM_API_KEY` carregadas apenas como variáveis efêmeras de sessão.
- [ ] Logs configurados com redação ativa e sem gravação de prompts sensíveis.
- [ ] `scripts/Test-AiGatewayBaseline.ps1` executado com resultado `PASS`.
- [ ] Nenhum arquivo local não sanitizado rastreado pelo Git (`.gitignore` respeitado).
- [ ] Pipeline Gitleaks v8.24.2 aprovado sem achados.
