# Infraestrutura de IA Local Multi-Agente

[![Gitleaks Secret Scan](https://github.com/elliveltho/infraestrutura-ia/actions/workflows/gitleaks.yml/badge.svg)](https://github.com/elliveltho/infraestrutura-ia/actions/workflows/gitleaks.yml)
[![Licença: MIT](https://img.shields.io/badge/Licen%C3%A7a-MIT-blue.svg)](LICENSE)
[![Segurança: Zero Trust Loopback](https://img.shields.io/badge/Seguran%C3%A7a-Zero%20Trust%20Loopback-0f766e.svg)](docs/CONTROLES-SEGURANCA.md)

Arquitetura de referência **sanitizada** e **segura por design (Zero Trust)** para operação de **Infraestrutura de IA Local Multi-Agente**, combinando:

- **Antigravity**: camada de orquestração estratégica, planejamento, decomposição de tarefas e tomada de decisão governada.
- **OmniRoute**: gateway local de inferência vinculado exclusivamente à interface de loopback (`127.0.0.1:<GATEWAY_PORT>`), com roteamento multi-modelo, fallback resiliente e autenticação obrigatória.
- **NVIDIA NIM**: camada de inferência para modelos especializados, acessada somente através do gateway local com credenciais injetadas em tempo de execução.

> [!IMPORTANT]
> Este repositório é um blueprint público sanitizado. Nenhum segredo, token, endereço IP privado real, porta privada real, inventário de máquina ou dado de cliente é armazenado aqui. Todos os exemplos utilizam placeholders explícitos (`<GATEWAY_PORT>`, `<NVIDIA_NIM_BASE_URL>`, `OMNIROUTE_API_KEY`, `NVIDIA_NIM_API_KEY`).

## Fluxo Arquitetural

```mermaid
flowchart LR
    U["Usuário"] --> O["Orquestrador (Antigravity)"]
    O --> P["Política de Autonomia (Níveis 1/2/3)"]
    P --> S["Subagentes Especializados"]
    S --> G["Gateway Local (OmniRoute em 127.0.0.1:<GATEWAY_PORT>)"]
    G --> PR["Provedores (NVIDIA NIM / Fallback)"]
    PR --> D["Gate DevSecOps"]
    D --> O
```

## Estrutura do Repositório

### Documentação Executiva e Técnica

- [docs/ARQUITETURA-REFERENCIA.md](docs/ARQUITETURA-REFERENCIA.md) — camadas de orquestração, separação entre execução determinística e inferência probabilística, isolamento de contexto e observabilidade sanitizada.
- [docs/GOVERNANCA-E-AUTONOMIA.md](docs/GOVERNANCA-E-AUTONOMIA.md) — matriz de autonomia em 3 níveis de risco, aprovação humana explícita para operações restritas e trilha de auditoria.
- [docs/CONTROLES-SEGURANCA.md](docs/CONTROLES-SEGURANCA.md) — bind exclusivo em loopback, autenticação obrigatória (`HTTP 401`), prevenção de exfiltração, redação de tokens e varredura contínua de segredos.

### Papéis Multi-Agente (Exemplos Sanitizados)

- [agents/engenharia.agent.example.md](agents/engenharia.agent.example.md) — implementação, refatoração e validação determinística de código e automações.
- [agents/seguranca.agent.example.md](agents/seguranca.agent.example.md) — revisão Zero Trust, análise de exposição, controle de segredos e hardening.
- [agents/qualidade.agent.example.md](agents/qualidade.agent.example.md) — testes automatizados, critérios de aceite, análise estática e regressão.
- [agents/documentacao.agent.example.md](agents/documentacao.agent.example.md) — documentação técnica sanitizada, diagramas e governança editorial.

### Configuração e Validação

- [config/gateway.config.example.json](config/gateway.config.example.json) — modelo de configuração do gateway local com placeholders obrigatórios.
- [scripts/Test-AiGatewayBaseline.ps1](scripts/Test-AiGatewayBaseline.ps1) — auditoria PowerShell 7 de baseline (loopback bind e rejeição de requisições sem credencial).

### Governança do Repositório

- [SECURITY.md](SECURITY.md) — política de reporte responsável de vulnerabilidades e diretrizes Zero-Leak.
- [CONTRIBUTING.md](CONTRIBUTING.md) — padrão de contribuição, checklist de revisão e validação pré-commit.
- [LICENSE](LICENSE) — licença MIT.
- [.github/workflows/gitleaks.yml](.github/workflows/gitleaks.yml) — pipeline de detecção contínua de segredos (Gitleaks v8.24.2).

## Inicialização Segura (Variáveis de Ambiente Efêmeras)

Nunca grave credenciais em arquivos `.env` versionados, scripts, parâmetros de linha de comando ou logs. Injete os segredos exclusivamente na sessão atual (PowerShell 7):

```powershell
# Solicite os valores de forma mascarada, sem expô-los no histórico do shell
$env:OMNIROUTE_API_KEY  = [Runtime.InteropServices.Marshal]::PtrToStringAuto(
    [Runtime.InteropServices.Marshal]::SecureStringToBSTR(
        (Read-Host -Prompt 'Informe OMNIROUTE_API_KEY' -AsSecureString)
    )
)

$env:NVIDIA_NIM_API_KEY = [Runtime.InteropServices.Marshal]::PtrToStringAuto(
    [Runtime.InteropServices.Marshal]::SecureStringToBSTR(
        (Read-Host -Prompt 'Informe NVIDIA_NIM_API_KEY' -AsSecureString)
    )
)

# Defina a porta e a URL base apenas no escopo da sessão
$env:GATEWAY_PORT        = '<GATEWAY_PORT>'
$env:NVIDIA_NIM_BASE_URL = '<NVIDIA_NIM_BASE_URL>'
```

Para validar o baseline de segurança do gateway local em execução:

```powershell
./scripts/Test-AiGatewayBaseline.ps1 `
    -GatewayPort ([int]$env:GATEWAY_PORT) `
    -ExpectedBindAddress '127.0.0.1'
```

Ao encerrar a sessão operacional, remova as credenciais efêmeras da memória:

```powershell
Remove-Item Env:OMNIROUTE_API_KEY, Env:NVIDIA_NIM_API_KEY -ErrorAction SilentlyContinue
```

## Princípios de Operação

1. **Loopback First**: o gateway local jamais é publicado em `0.0.0.0`, `::` ou interfaces LAN/WAN.
2. **Default Deny**: requisições sem credencial válida são bloqueadas (`HTTP 401` ou `HTTP 403`).
3. **Menor Privilégio**: cada subagente atua apenas dentro do escopo, das ferramentas e do nível de autonomia atribuídos.
4. **Determinismo antes de Inferência**: validações de segurança, sintaxe e política são executadas por ferramentas determinísticas, não apenas por julgamento probabilístico do modelo.
5. **Zero-Leak Contínuo**: toda alteração passa por revisão editorial e varredura automatizada com Gitleaks.

---

## Licença

Distribuído sob a licença MIT. Consulte [LICENSE](LICENSE) para detalhes.

---

## Portfólio e Ecossistema

Parte do portfólio técnico de [**Elliveltho Barbosa**](https://github.com/elliveltho) — explore os demais projetos relacionados:

| Projeto | Foco |
| :--- | :--- |
| [**m365-toolkit**](https://github.com/elliveltho/m365-toolkit) | Toolkit PowerShell 7 *read-only* para auditoria e governança Microsoft 365 (`MS-102`) |
| [**m365-places-qr-checkin**](https://github.com/elliveltho/m365-places-qr-checkin) | Solução de check-in com QR Code integrada ao ecossistema Microsoft 365 |
| [**certifica-studio**](https://github.com/elliveltho/certifica-studio) | Engenharia de conteúdo educacional e laboratórios isolados para certificações Microsoft |

<sub>Mantido por [Elliveltho Barbosa](https://github.com/elliveltho) · Perfil principal: [github.com/elliveltho](https://github.com/elliveltho)</sub>
