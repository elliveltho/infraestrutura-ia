# Arquitetura de Referência — Infraestrutura de IA Local Multi-Agente

Este documento descreve a arquitetura de referência sanitizada para execução local e governada de fluxos multi-agente, integrando **Antigravity** (orquestração), **OmniRoute** (gateway local em loopback) e **NVIDIA NIM** (inferência especializada).

## 1. Visão em Camadas

```mermaid
flowchart TB
    subgraph L1["Camada 1 — Interface e Orquestração"]
        U["Usuário / Operador"]
        O["Orquestrador (Antigravity)"]
    end

    subgraph L2["Camada 2 — Governança e Políticas"]
        POL["Política de Autonomia (Níveis 1/2/3)"]
        ISO["Isolamento de Contexto por Tarefa"]
    end

    subgraph L3["Camada 3 — Execução Multi-Agente"]
        A1["Engenharia"]
        A2["Segurança"]
        A3["Qualidade"]
        A4["Documentação"]
    end

    subgraph L4["Camada 4 — Gateway Local (Zero Trust Loopback)"]
        GW["OmniRoute em 127.0.0.1:<GATEWAY_PORT>"]
        AUTH["Validação de OMNIROUTE_API_KEY"]
        RT["Roteamento Multi-Modelo e Fallback"]
    end

    subgraph L5["Camada 5 — Provedores de Inferência"]
        NIM["NVIDIA NIM (<NVIDIA_NIM_BASE_URL>)"]
        FB["Provedor de Fallback Autorizado"]
    end

    subgraph L6["Camada 6 — Verificação e Observabilidade"]
        DET["Gate DevSecOps (AST / Testes / Gitleaks)"]
        OBS["Logs Estruturados e Redigidos"]
    end

    U --> O
    O --> POL
    POL --> ISO
    ISO --> A1
    ISO --> A2
    ISO --> A3
    ISO --> A4
    A1 --> GW
    A2 --> GW
    A3 --> GW
    A4 --> GW
    GW --> AUTH
    AUTH --> RT
    RT --> NIM
    RT -.-> FB
    A1 --> DET
    A2 --> DET
    A3 --> DET
    A4 --> DET
    GW --> OBS
    DET --> OBS
```

### Responsabilidades por Camada

| Camada | Componente | Responsabilidade Principal |
| --- | --- | --- |
| Interface e Orquestração | Antigravity | Interpreta o objetivo, decompõe o plano de ação, delega tarefas a subagentes e consolida decisões finais. |
| Governança e Políticas | Motor de Política | Classifica ações nos Níveis 1, 2 ou 3, exige aprovação humana para operações restritas e impõe menor privilégio. |
| Execução Multi-Agente | Subagentes Especializados | Executam escopos delimitados (engenharia, segurança, qualidade e documentação) sem compartilhamento indiscriminado de segredos. |
| Gateway Local | OmniRoute (`127.0.0.1:<GATEWAY_PORT>`) | Centraliza chamadas de inferência, exige autenticação (`OMNIROUTE_API_KEY`), aplica limites, roteamento por perfil e fallback controlado. |
| Provedores de Inferência | NVIDIA NIM / Fallback | Fornecem modelos especializados via `<NVIDIA_NIM_BASE_URL>` com credencial isolada (`NVIDIA_NIM_API_KEY`). |
| Verificação e Observabilidade | Gate DevSecOps e Logs Sanitizados | Validam código, políticas e ausência de segredos de forma determinística antes de aprovar entregas. |

## 2. Execução Determinística vs. Inferência Probabilística

Um erro comum em arquiteturas de IA é delegar decisões críticas de conformidade exclusivamente à saída textual do modelo. Esta referência adota a separação estrita:

| Dimensão | Execução Determinística | Inferência Probabilística |
| --- | --- | --- |
| Natureza | Reprodutível, auditável e baseada em regras explícitas | Contextual, criativa e sujeita a variação estocástica |
| Exemplos | Análise AST de scripts PowerShell, testes automatizados, checagem de bind em loopback, validação `HTTP 401`, varredura Gitleaks | Síntese arquitetural, geração de código inicial, revisão editorial, triagem preliminar de incidentes |
| Autoridade | **Decisória** (bloqueia ou aprova a transição no Gate DevSecOps) | **Consultiva / Propositiva** (propõe artefatos que precisam ser verificados) |
| Tratamento de Falha | Falha fechada (*fail-closed*) | Replanejamento controlado, fallback de modelo ou escalação humana |

> [!TIP]
> Sempre que uma propriedade puder ser comprovada por uma verificação determinística (por exemplo, `Get-NetTCPConnection`, parser AST ou scanner de segredos), a arquitetura exige evidência determinística em vez de afirmação textual do agente.

## 3. Isolamento de Contexto

Para reduzir superfície de vazamento (*data leakage*) e contaminação entre tarefas:

1. **Escopo mínimo por subagente**: cada agente recebe apenas os arquivos, requisitos e restrições necessários para sua missão específica.
2. **Segregação de credenciais**: nenhum subagente recebe `NVIDIA_NIM_API_KEY` diretamente; os segredos de provedor permanecem confinados ao processo do gateway local.
3. **Fronteira de workspace**: gravações ficam restritas ao diretório de projeto explicitamente autorizado, sem persistir artefatos sensíveis em diretórios globais ou temporários não controlados.
4. **Roteamento sem estado compartilhado**: chamadas ao gateway não compartilham contexto de conversa entre clientes ou projetos distintos.
5. **Saída sanitizada**: relatórios consolidados removem caminhos locais, portas privadas reais, IPs internos, tokens e metadados de inventário.

## 4. Roteamento Multi-Modelo e Fallback

O gateway local (`config/gateway.config.example.json`) encapsula a complexidade de seleção de modelos:

- **Perfil primário**: direciona requisições para **NVIDIA NIM** (`<NVIDIA_NIM_BASE_URL>`) conforme especialidade (raciocínio, código, documentação).
- **Fallback controlado**: diante de indisponibilidade, timeout ou limite de taxa (*rate limit*), o gateway aciona apenas provedores previamente homologados na política local, mantendo a mesma exigência de autenticação e redação de logs.
- **Circuit breaker e timeouts**: previnem bloqueios em cascata quando um provedor upstream degrada.
- **Desacoplamento**: os subagentes interagem exclusivamente com o contrato HTTP local do gateway, permitindo trocar modelos sem alterar a orquestração.

## 5. Observabilidade Sanitizada

A observabilidade precisa equilibrar capacidade diagnóstica e sigilo operacional:

- **Campos permitidos em log**: timestamp UTC, `correlationId`, identificador do papel do agente, rota lógica, código de status HTTP, latência em milissegundos, nome do provedor lógico e categoria de erro.
- **Campos proibidos em log**: cabeçalhos `Authorization`, chaves de API, corpo integral de prompts/respostas quando contiverem dados internos, caminhos pessoais, portas privadas reais e IPs não necessários à auditoria.
- **Correlação ponta a ponta**: cada tarefa recebe um identificador opaco de correlação propagado entre orquestrador, subagente e gateway para auditoria sem exposição de conteúdo.
- **Retenção mínima**: logs operacionais locais são rotacionados automaticamente e excluídos do versionamento Git via `.gitignore`.
