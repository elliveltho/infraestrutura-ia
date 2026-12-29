# Política de Segurança

## Princípio Zero-Leak

Este repositório contém exclusivamente documentação, modelos de configuração e scripts sanitizados de referência. **É estritamente proibido** submeter:

- Chaves de API, tokens, segredos OAuth, certificados privados ou hashes sensíveis.
- Portas privadas reais (utilize `<GATEWAY_PORT>`).
- Endereços IP privados reais ou endpoints internos (utilize `<NVIDIA_NIM_BASE_URL>` e `127.0.0.1:<GATEWAY_PORT>`).
- Caminhos locais pessoais de estações de trabalho ou inventários reais de hardware/rede.
- Nomes, identificadores ou artefatos de clientes, tenants ou ambientes de produção.

## Versões Suportadas

| Versão / Branch | Status |
| --- | --- |
| `main` | Suportada com atualizações contínuas de segurança |

## Reporte de Vulnerabilidades

Caso identifique uma vulnerabilidade de segurança, exposição acidental de segredo ou falha nos controles recomendados:

1. **Não** abra uma issue pública contendo detalhes exploráveis, credenciais ou dados sensíveis.
2. Envie um relato privado ao mantenedor por meio dos recursos privados de segurança do repositório (GitHub Security Advisories), descrevendo:
   - arquivo ou componente afetado;
   - impacto potencial e pré-condições;
   - evidências sanitizadas (sem tokens ou segredos reais);
   - sugestão de mitigação, se disponível.
3. Em caso de exposição acidental de credencial em um fork ou branch, revogue e rotacione imediatamente o segredo antes de qualquer limpeza de histórico.

## Controles Automatizados

Todo `push` e `pull_request` direcionado à branch `main` executa a varredura de segredos via [Gitleaks](.github/workflows/gitleaks.yml) cobrindo histórico Git (`gitleaks git`) e árvore de trabalho (`gitleaks dir`).
