# Governança e Modelo de Autonomia

Este documento define o modelo de governança baseado em risco para operação multi-agente na arquitetura **Antigravity + OmniRoute + NVIDIA NIM**. O objetivo é maximizar produtividade segura sem abrir mão de controle humano sobre ações de maior impacto.

## 1. Matriz de Autonomia em 3 Níveis de Risco

| Nível | Classificação | Escopo Permitido | Controle Obrigatório | Exemplos |
| --- | --- | --- | --- | --- |
| **Nível 1** | **Execução Automática / Somente Leitura** | Consultas, leitura de documentação, análise estática, diagnósticos não destrutivos e geração de propostas em rascunho. | Execução contínua com registro de auditoria sanitizado e limites de escopo. | Validação AST, consulta de status em loopback, leitura de repositório local, revisão de código sem escrita. |
| **Nível 2** | **Execução Supervisionada** | Alterações locais reversíveis, criação de documentação sanitizada, scripts de referência, testes em sandbox e commits em branches de trabalho. | Supervisão do orquestrador, validação determinística no Gate DevSecOps e trilha de alterações revisável (*diff*). | Edição de arquivos no workspace do projeto, execução de testes unitários locais, atualização de `README.md` ou `docs/`. |
| **Nível 3** | **Execução Restrita** | Operações com impacto externo, persistência em nuvem, alteração de identidade/permissões, publicação de pacotes/releases ou qualquer **escrita em nuvem e tenants Microsoft 365**. | **Aprovação humana explícita e prévia** antes da execução, com escopo exato, plano de rollback e confirmação do alvo. | Alterações em Azure/Microsoft Entra ID, políticas Intune/Exchange/SharePoint, criação/exclusão de recursos cloud, `git push` para `main` protegido, rotação de segredos em produção. |

> [!WARNING]
> Nenhum agente ou subagente está autorizado a promover uma ação de Nível 3 para Nível 2 ou Nível 1. Em caso de dúvida sobre o impacto ou reversibilidade de uma operação, ela deve ser classificada automaticamente no **nível mais restritivo**.

## 2. Regras para Aprovação Humana Explícita (Nível 3)

Toda solicitação de execução Nível 3 deve apresentar ao aprovador humano, em formato objetivo e sanitizado:

1. **Ação exata**: o comando, operação de API ou mudança declarativa pretendida.
2. **Alvo lógico**: ambiente ou recurso afetado (sem expor segredos ou identificadores proibidos).
3. **Justificativa e risco**: impacto esperado, usuários/serviços potencialmente afetados e classificação de criticidade.
4. **Reversibilidade / Rollback**: procedimento objetivo para desfazer a mudança em caso de anomalia.
5. **Verificação pós-mudança**: teste determinístico que confirmará o estado desejado.

A aprovação é **pontual** (válida apenas para a operação descrita) e **não transferível** para ações subsequentes.

## 3. Separação de Deveres entre Agentes

```mermaid
flowchart LR
    REQ["Demanda"] --> ORQ["Orquestrador (Antigravity)"]
    ORQ --> ENG["Engenharia (Implementação)"]
    ORQ --> DOC["Documentação (Sanitização)"]
    ENG --> SEC["Segurança (Revisão Zero Trust)"]
    ENG --> QA["Qualidade (Validação Determinística)"]
    DOC --> SEC
    SEC --> GATE{"Gate DevSecOps"}
    QA --> GATE
    GATE -->|"Aprovado (N1/N2)"| DONE["Entrega"]
    GATE -->|"Nível 3"| HUM["Aprovação Humana Explícita"]
    HUM -->|"Autorizado"| DONE
    GATE -->|"Reprovado"| ENG
```

- Quem **implementa** não aprova sozinho o controle de segurança.
- O papel de **segurança** possui poder de bloqueio (*veto*) quando houver risco de exposição de segredo, bind fora de loopback ou ausência de autenticação.
- O papel de **qualidade** bloqueia entregas sem validação sintática/estática ou com regressões conhecidas.
- O papel de **documentação** assegura aderência à política Zero-Leak antes da publicação.

## 4. Ciclo de Vida de Credenciais e Exceções

- **Credenciais efêmeras**: injetadas apenas por sessão de execução (`OMNIROUTE_API_KEY`, `NVIDIA_NIM_API_KEY`), nunca gravadas em código ou documentação.
- **Gestão de exceções**: qualquer desvio temporário de política (por exemplo, desabilitação momentânea de um provedor com ativação de fallback) exige registro com justificativa, responsável, prazo máximo e critério de encerramento.
- **Revisão periódica**: a matriz de papéis, permissões e níveis de autonomia deve ser revisada sempre que um novo provedor, ferramenta ou integração externa for adicionado.
