$ErrorActionPreference = 'Stop'

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$composeFile = Join-Path $repoRoot 'infrastructure/compose.yaml'
$loadTestingPath = (Resolve-Path $PSScriptRoot).Path
$resultsDirectory = Join-Path $PSScriptRoot 'results'
$reportPath = Join-Path $resultsDirectory ('topology-comparison-' + (Get-Date -Format 'yyyy-MM-dd-HHmmss') + '.md')
$dockerConfigPath = if ($env:DOCKER_CONFIG) { $env:DOCKER_CONFIG } else { Join-Path $env:TEMP 'scalesocket-docker-config' }
$env:DOCKER_CONFIG = $dockerConfigPath
$volumeSpec = "${loadTestingPath}:/scripts:ro"

New-Item -ItemType Directory -Force -Path $resultsDirectory | Out-Null

function Invoke-Compose {
  param([Parameter(Mandatory)][string[]]$ComposeArguments)

  & docker compose -f $composeFile @ComposeArguments
  if ($LASTEXITCODE -ne 0) {
    throw "docker compose $($ComposeArguments -join ' ') failed with exit code $LASTEXITCODE."
  }
}

function Convert-MemoryToMiB {
  param([Parameter(Mandatory)][string]$Value)

  $match = [regex]::Match($Value, '(?<value>[\d.]+)(?<unit>GiB|MiB|KiB|B)')
  if (-not $match.Success) { return $null }

  $number = [double]::Parse($match.Groups['value'].Value, [Globalization.CultureInfo]::InvariantCulture)
  switch ($match.Groups['unit'].Value) {
    'GiB' { return $number * 1024 }
    'MiB' { return $number }
    'KiB' { return $number / 1024 }
    'B' { return $number / 1MB }
  }
}

function Invoke-K6Run {
  param(
    [Parameter(Mandatory)][string]$Topology,
    [Parameter(Mandatory)][string]$Scenario,
    [Parameter(Mandatory)][string[]]$K6Environment
  )

  $statsPath = Join-Path $env:TEMP ('scalesocket-stats-' + [guid]::NewGuid().ToString('N') + '.csv')
  $statsJob = Start-Job -ArgumentList $statsPath, $dockerConfigPath -ScriptBlock {
    param($OutputPath, $DockerConfig)
    $env:DOCKER_CONFIG = $DockerConfig
    while ($true) {
      docker stats --no-stream --format '{{.Name}},{{.CPUPerc}},{{.MemUsage}}' |
        Out-File -LiteralPath $OutputPath -Append -Encoding ascii
      Start-Sleep -Seconds 5
    }
  }

  try {
    $dockerArguments = @(
      'run', '--rm', '-i', '--network', 'scalesocket_backend',
      '-v', $volumeSpec
    ) + $K6Environment + @(
      'grafana/k6:0.56.0', 'run', '--quiet', "/scripts/$Scenario.js"
    )
    $k6Output = & docker @dockerArguments
    $k6ExitCode = $LASTEXITCODE
  }
  finally {
    Stop-Job $statsJob -ErrorAction SilentlyContinue
    Remove-Job $statsJob -Force -ErrorAction SilentlyContinue
  }

  $stats = foreach ($line in (Get-Content -LiteralPath $statsPath -ErrorAction SilentlyContinue)) {
    $fields = $line -split ',', 3
    if ($fields.Count -ne 3) { continue }
    $cpuText = $fields[1].Trim().TrimEnd('%')
    $cpu = 0.0
    if (-not [double]::TryParse($cpuText, [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$cpu)) { continue }
    $memory = Convert-MemoryToMiB -Value $fields[2]
    if ($null -eq $memory) { continue }
    [pscustomobject]@{ Container = $fields[0]; CpuPercent = $cpu; MemoryMiB = $memory }
  }
  Remove-Item -LiteralPath $statsPath -Force -ErrorAction SilentlyContinue

  Add-Content -LiteralPath $reportPath -Encoding utf8 -Value "### $Topology / $Scenario"
  Add-Content -LiteralPath $reportPath -Encoding utf8 -Value ''
  Add-Content -LiteralPath $reportPath -Encoding utf8 -Value '```text'
  Add-Content -LiteralPath $reportPath -Encoding utf8 -Value ($k6Output -join "`n")
  Add-Content -LiteralPath $reportPath -Encoding utf8 -Value '```'
  Add-Content -LiteralPath $reportPath -Encoding utf8 -Value ''

  if ($stats) {
    Add-Content -LiteralPath $reportPath -Encoding utf8 -Value '| Container | Samples | Mean CPU | Peak CPU | Peak memory |'
    Add-Content -LiteralPath $reportPath -Encoding utf8 -Value '|---|---:|---:|---:|---:|'
    foreach ($group in ($stats | Group-Object Container | Sort-Object Name)) {
      $meanCpu = ($group.Group | Measure-Object CpuPercent -Average).Average
      $peakCpu = ($group.Group | Measure-Object CpuPercent -Maximum).Maximum
      $peakMemory = ($group.Group | Measure-Object MemoryMiB -Maximum).Maximum
      Add-Content -LiteralPath $reportPath -Encoding utf8 -Value ("| {0} | {1} | {2:N2}% | {3:N2}% | {4:N1} MiB |" -f $group.Name, $group.Count, $meanCpu, $peakCpu, $peakMemory)
    }
    Add-Content -LiteralPath $reportPath -Encoding utf8 -Value ''
  }
  else {
    Add-Content -LiteralPath $reportPath -Encoding utf8 -Value 'Docker resource samples were unavailable for this run.'
    Add-Content -LiteralPath $reportPath -Encoding utf8 -Value ''
  }

  if ($k6ExitCode -ne 0) {
    throw "k6 $Scenario run for $Topology failed with exit code $k6ExitCode. See $reportPath."
  }
}

@(
  "# Topology and NGINX policy comparison",
  '',
  "Date: $(Get-Date -Format 'yyyy-MM-dd')",
  '',
  '- k6 version: 0.56.0 (container)',
  '- Workload: `comparison` profile, up to 20 VUs, 70 seconds per scenario.',
  '- HTTP: static and health requests, one second think time per iteration.',
  '- WebSocket: session hold durations cycle through 5, 15, and 30 seconds.',
  '- Docker CPU and memory are sampled in a loop that waits five seconds between polls; tables report observed mean/peak CPU and peak memory by container.',
  '- Use the results as a local baseline. They do not represent cloud capacity.',
  '- Run one sample per topology; session totals can vary with the three configured WebSocket lifetimes.',
  ''
) | Set-Content -LiteralPath $reportPath -Encoding utf8

$topologies = @(
  @{ Name = 'single-server'; Config = '../nginx/nginx.single-server.conf'; EnabledServers = @('server1') },
  @{ Name = 'four-round-robin'; Config = '../nginx/nginx.conf'; EnabledServers = @('server1', 'server2', 'server3', 'server4') },
  @{ Name = 'four-least-connections'; Config = '../nginx/nginx.least-connections.conf'; EnabledServers = @('server1', 'server2', 'server3', 'server4') }
)

try {
  Invoke-Compose -ComposeArguments @('up', '--build', '-d')

  foreach ($topology in $topologies) {
    Invoke-Compose -ComposeArguments (@('up', '-d') + $topology.EnabledServers)
    $env:NGINX_CONFIG_FILE = $topology.Config
    Invoke-Compose -ComposeArguments @('up', '-d', '--force-recreate', 'nginx')

    $disabledServers = @('server1', 'server2', 'server3', 'server4') | Where-Object { $_ -notin $topology.EnabledServers }
    if ($disabledServers.Count -gt 0) {
      Invoke-Compose -ComposeArguments (@('stop') + $disabledServers)
    }

    Start-Sleep -Seconds 3
    $health = Invoke-RestMethod -Uri 'http://localhost:8080/health' -TimeoutSec 5
    if ($health.status -ne 'ok') { throw "Health check failed for $($topology.Name)." }
    Add-Content -LiteralPath $reportPath -Encoding utf8 -Value "## $($topology.Name)"
    Add-Content -LiteralPath $reportPath -Encoding utf8 -Value "Front-door health reported backend ``$($health.instanceId)``."
    Add-Content -LiteralPath $reportPath -Encoding utf8 -Value ''

    Invoke-K6Run -Topology $topology.Name -Scenario 'http' -K6Environment @('-e', 'PROFILE=comparison', '-e', 'BASE_URL=http://nginx')
    Invoke-K6Run -Topology $topology.Name -Scenario 'websocket' -K6Environment @('-e', 'PROFILE=comparison', '-e', 'SESSION_HOLD_MS=5000,15000,30000', '-e', 'WS_URL=ws://nginx/ws')
  }
}
finally {
  $env:NGINX_CONFIG_FILE = '../nginx/nginx.conf'
  Invoke-Compose -ComposeArguments (@('up', '-d') + @('server1', 'server2', 'server3', 'server4'))
  Invoke-Compose -ComposeArguments @('up', '-d', '--force-recreate', 'nginx')
}

Write-Output "Comparison complete. Results: $reportPath"
