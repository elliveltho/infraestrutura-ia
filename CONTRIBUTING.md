# Guia de Contribuição

Obrigado pelo interesse em contribuir com a arquitetura de referência **infraestrutura-ia**. Todas as contribuições devem preservar o caráter educativo, sanitizado e seguro por design (Zero Trust).

## Padrões Obrigatórios

1. **Idioma**: documentação, comentários técnicos e mensagens de ajuda em português brasileiro técnico e objetivo.
2. **Sanitização (Zero-Leak)**:
   - Use apenas placeholders (`<GATEWAY_PORT>`, `<NVIDIA_NIM_BASE_URL>`, `OMNIROUTE_API_KEY`, `NVIDIA_NIM_API_KEY`).
   - Nunca inclua caminhos pessoais, IPs privados reais, portas privadas reais, tokens ou dados de clientes.
3. **Scripts PowerShell (`.ps1`)**:
   - Incluir `#Requires -Version 7.0`, `Set-StrictMode -Version Latest`, `$ErrorActionPreference = 'Stop'` e `[CmdletBinding()]`.
   - Incluir Comment-Based Help completo em PT-BR (`.SYNOPSIS`, `.DESCRIPTION`, `.PARAMETER`, no mínimo 2 `.EXAMPLE` e `.NOTES`).
   - Nunca embutir credenciais, valores sensíveis ou encadeamentos incompatíveis.
   - Validar sintaxe AST no PowerShell 7 antes de abrir Pull Request.
4. **Configurações JSON**:
   - Publicar apenas arquivos `*.example.json` com placeholders explícitos.
   - Garantir bind padrão em `127.0.0.1` e autenticação obrigatória habilitada.

## Fluxo de Contribuição

1. Crie uma branch descritiva a partir de `main` (ex.: `docs/ajuste-governanca` ou `feat/nova-checagem-baseline`).
2. Faça alterações pequenas, coesas e documentadas.
3. Execute as validações locais antes do commit:
   - Validação de sintaxe AST dos scripts PowerShell alterados.
   - Revisão manual de termos sensíveis e placeholders.
   - Execução local do Gitleaks (se instalado): `gitleaks dir --redact --no-banner`.
4. Abra um Pull Request descrevendo objetivo, impacto de segurança e evidências das verificações executadas.
5. Aguarde aprovação da revisão e conclusão positiva do workflow **Gitleaks Secret Scan**.

## Código de Conduta

Mantenha interações respeitosas, técnicas e construtivas, focadas na evolução segura da engenharia de infraestrutura de IA.
