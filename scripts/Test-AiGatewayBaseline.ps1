#Requires -Version 7.0

<#
.SYNOPSIS
    Audita o baseline de segurança Zero Trust do gateway local de IA.

.DESCRIPTION
    Verifica de forma determinística e não destrutiva (Nível 1 - Somente Leitura)
    dois controles fundamentais do gateway local OmniRoute:
      1. Se o listener TCP na porta informada está restrito exclusivamente ao
         endereço de loopback esperado (127.0.0.1 ou ::1), usando
         Get-NetTCPConnection quando disponível no sistema operacional.
      2. Se uma requisição HTTP sem credenciais é rejeitada com HTTP 401
         (Unauthorized) ou HTTP 403 (Forbidden).

    Este script não lê, não imprime e não armazena chaves de API, tokens ou
    segredos de sessão.

.PARAMETER GatewayPort
    Porta TCP local configurada para o gateway de IA (faixa válida: 1 a 65535).
    Recomenda-se fornecê-la a partir de variável de ambiente da sessão
    (representando o placeholder <GATEWAY_PORT>).

.PARAMETER ExpectedBindAddress
    Endereço de loopback autorizado para o bind do gateway local.
    Valores aceitos: '127.0.0.1' ou '::1'.

.PARAMETER ProbePath
    Caminho relativo da rota protegida utilizada para testar a rejeição de
    chamadas sem autenticação. Valor padrão: '/v1/models'.

.PARAMETER TimeoutSeconds
    Tempo limite, em segundos, para a requisição HTTP de verificação.
    Faixa válida: 1 a 60. Valor padrão: 5.

.EXAMPLE
    ./scripts/Test-AiGatewayBaseline.ps1 -GatewayPort ([int]$env:GATEWAY_PORT) -ExpectedBindAddress '127.0.0.1'

    Audita o bind exclusivo em IPv4 loopback (127.0.0.1) e confirma que chamadas
    sem credencial para '/v1/models' retornam HTTP 401 ou HTTP 403.

.EXAMPLE
    ./scripts/Test-AiGatewayBaseline.ps1 -GatewayPort ([int]$env:GATEWAY_PORT) -ExpectedBindAddress '::1' -ProbePath '/v1/chat/completions' -TimeoutSeconds 10

    Audita o bind em IPv6 loopback (::1) com rota protegida e timeout
    personalizados.

.NOTES
    Requisitos : PowerShell 7.0 ou superior.
    Classificação: Nível 1 (Execução Automática / Somente Leitura).
    Segurança  : Nenhum segredo é aceito, logado ou persistido por este script.
    Observação : Em sistemas sem o cmdlet Get-NetTCPConnection, a etapa de
                 inspeção de socket é marcada como 'SKIP' e a validação HTTP
                 sem autenticação permanece ativa.
#>
[CmdletBinding()]
[OutputType([PSCustomObject])]
param(
    [Parameter(Mandatory = $true)]
    [ValidateRange(1, 65535)]
    [int]$GatewayPort,

    [Parameter(Mandatory = $true)]
    [ValidateSet('127.0.0.1', '::1')]
    [string]$ExpectedBindAddress,

    [Parameter(Mandatory = $false)]
    [ValidatePattern('^/')]
    [string]$ProbePath = '/v1/models',

    [Parameter(Mandatory = $false)]
    [ValidateRange(1, 60)]
    [int]$TimeoutSeconds = 5
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Test-LoopbackSocketBinding {
    <#
    .SYNOPSIS
        Inspeciona os sockets TCP em escuta para a porta do gateway.
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory = $true)]
        [int]$Port,

        [Parameter(Mandatory = $true)]
        [string]$ExpectedAddress
    )

    $netTcpCommand = Get-Command -Name 'Get-NetTCPConnection' -ErrorAction SilentlyContinue
    if ($null -eq $netTcpCommand) {
        return [PSCustomObject]@{
            Check             = 'LoopbackBind'
            Status            = 'SKIP'
            ObservedAddresses = @()
            Detail            = 'Cmdlet Get-NetTCPConnection indisponível neste ambiente; execute inspeção equivalente de sockets locais.'
        }
    }

    try {
        $listeners = @(
            Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction Stop
        )
    }
    catch [Microsoft.PowerShell.Cmdletization.Cim.CimJobException] {
        return [PSCustomObject]@{
            Check             = 'LoopbackBind'
            Status            = 'FAIL'
            ObservedAddresses = @()
            Detail            = 'Nenhum socket TCP em estado Listen foi encontrado para a porta informada.'
        }
    }
    catch {
        return [PSCustomObject]@{
            Check             = 'LoopbackBind'
            Status            = 'FAIL'
            ObservedAddresses = @()
            Detail            = "Falha ao consultar sockets TCP locais: $($_.Exception.Message)"
        }
    }

    if ($listeners.Count -eq 0) {
        return [PSCustomObject]@{
            Check             = 'LoopbackBind'
            Status            = 'FAIL'
            ObservedAddresses = @()
            Detail            = 'Nenhum listener TCP ativo encontrado para a porta informada.'
        }
    }

    $observedAddresses = @(
        $listeners |
            ForEach-Object { [string]$_.LocalAddress } |
            Sort-Object -Unique
    )

    $allowedLoopbackAddresses = @('127.0.0.1', '::1')
    $nonLoopbackAddresses = @(
        $observedAddresses | Where-Object { $_ -notin $allowedLoopbackAddresses }
    )
    $unexpectedLoopbackAddresses = @(
        $observedAddresses | Where-Object { $_ -in $allowedLoopbackAddresses -and $_ -ne $ExpectedAddress }
    )

    if ($nonLoopbackAddresses.Count -gt 0) {
        return [PSCustomObject]@{
            Check             = 'LoopbackBind'
            Status            = 'FAIL'
            ObservedAddresses = $observedAddresses
            Detail            = "Exposição fora de loopback detectada ($($nonLoopbackAddresses -join ', '))."
        }
    }

    if ($unexpectedLoopbackAddresses.Count -gt 0) {
        return [PSCustomObject]@{
            Check             = 'LoopbackBind'
            Status            = 'FAIL'
            ObservedAddresses = $observedAddresses
            Detail            = "Listener em loopback divergente do esperado ($ExpectedAddress): $($observedAddresses -join ', ')."
        }
    }

    return [PSCustomObject]@{
        Check             = 'LoopbackBind'
        Status            = 'PASS'
        ObservedAddresses = $observedAddresses
        Detail            = "Listener restrito ao endereço de loopback esperado ($ExpectedAddress)."
    }
}

function Test-UnauthenticatedRejection {
    <#
    .SYNOPSIS
        Valida se o gateway rejeita requisições HTTP sem credencial.
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory = $true)]
        [string]$BindAddress,

        [Parameter(Mandatory = $true)]
        [int]$Port,

        [Parameter(Mandatory = $true)]
        [string]$Path,

        [Parameter(Mandatory = $true)]
        [int]$RequestTimeoutSeconds
    )

    $uriBuilder = [System.UriBuilder]::new('http', $BindAddress, $Port, $Path)
    $probeUri = $uriBuilder.Uri

    try {
        $response = Invoke-WebRequest `
            -Uri $probeUri `
            -Method Get `
            -SkipHttpErrorCheck `
            -TimeoutSec $RequestTimeoutSeconds `
            -MaximumRedirection 0 `
            -ErrorAction Stop

        $statusCode = [int]$response.StatusCode
        if ($statusCode -in @(401, 403)) {
            return [PSCustomObject]@{
                Check      = 'UnauthenticatedRejection'
                Status     = 'PASS'
                HttpStatus = $statusCode
                Detail     = "Requisição sem credencial rejeitada corretamente com HTTP $statusCode."
            }
        }

        return [PSCustomObject]@{
            Check      = 'UnauthenticatedRejection'
            Status     = 'FAIL'
            HttpStatus = $statusCode
            Detail     = "Resposta inesperada sem credencial (HTTP $statusCode). Esperado: HTTP 401 ou HTTP 403."
        }
    }
    catch {
        return [PSCustomObject]@{
            Check      = 'UnauthenticatedRejection'
            Status     = 'FAIL'
            HttpStatus = $null
            Detail     = "Não foi possível concluir a verificação HTTP em loopback: $($_.Exception.Message)"
        }
    }
}

Write-Verbose 'Iniciando auditoria determinística de baseline do gateway local de IA.'

$bindResult = Test-LoopbackSocketBinding -Port $GatewayPort -ExpectedAddress $ExpectedBindAddress
$authResult = Test-UnauthenticatedRejection `
    -BindAddress $ExpectedBindAddress `
    -Port $GatewayPort `
    -Path $ProbePath `
    -RequestTimeoutSeconds $TimeoutSeconds

$overallStatus = if ($bindResult.Status -eq 'FAIL' -or $authResult.Status -eq 'FAIL') {
    'FAIL'
}
elseif ($bindResult.Status -eq 'SKIP') {
    'PASS_WITH_SKIP'
}
else {
    'PASS'
}

if ($overallStatus -eq 'FAIL') {
    Write-Warning 'Baseline de segurança REPROVADO. Revise os detalhes sanitizados retornados.'
}

[PSCustomObject]@{
    TimestampUtc           = [DateTime]::UtcNow.ToString('o')
    ExpectedBindAddress    = $ExpectedBindAddress
    TargetPortPlaceholder  = '<GATEWAY_PORT>'
    ProbePath              = $ProbePath
    LoopbackBindCheck      = $bindResult
    UnauthenticatedCheck   = $authResult
    OverallStatus          = $overallStatus
}
