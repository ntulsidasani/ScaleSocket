$ErrorActionPreference = 'Stop'

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$composeFile = Join-Path $repoRoot 'infrastructure/compose.yaml'
$loadTestingPath = (Resolve-Path $PSScriptRoot).Path
$resultsDirectory = Join-Path $PSScriptRoot 'results'
$reportPath = Join-Path $resultsDirectory ('load-profiles-' + (Get-Date -Format 'yyyy-MM-dd-HHmmss') + '.md')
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
    [Parameter(Mandatory)][string]$Profile,
    [Parameter(Mandatory)][string]$Scenario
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
      '-v', $volumeSpec,
      '-e', "PROFILE=$Profile",
      '-e', 'BASE_URL=http://nginx',
      '-e', 'WS_URL=ws://nginx/ws',
      '-e', 'SESSION_HOLD_MS=5000,15000,30000',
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

  Add-Content -LiteralPath $reportPath -Encoding utf8 -Value "## $Profile / $Scenario (k6 exit code $k6ExitCode)"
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
}

@(
  '# Higher-load local profiles',
  '',
  "Date: $(Get-Date -Format 'yyyy-MM-dd')",
  '',
  '- Topology: four servers, round-robin NGINX.',
  '- k6: 0.56.0 container attached to the Compose backend network.',
  '- Sustained: ramp to 25 VUs, hold for five minutes, ramp down.',
  '- Stress: staged ramp through 10, 50, and 100 VUs.',
  '- WebSocket session durations cycle through 5, 15, and 30 seconds.',
  '- Docker resource sampler polls in a loop with a five-second wait between polls.',
  '- A nonzero k6 exit code or failed threshold is retained as an observed outcome.',
  ''
) | Set-Content -LiteralPath $reportPath -Encoding utf8

Invoke-Compose -ComposeArguments (@('up', '-d') + @('server1', 'server2', 'server3', 'server4'))
$env:NGINX_CONFIG_FILE = '../nginx/nginx.conf'
Invoke-Compose -ComposeArguments @('up', '-d', '--force-recreate', 'nginx')
Start-Sleep -Seconds 3

foreach ($profile in @('sustained', 'stress')) {
  foreach ($scenario in @('http', 'websocket')) {
    Invoke-K6Run -Profile $profile -Scenario $scenario
  }
}

Write-Output "Load profiles complete. Results: $reportPath"
