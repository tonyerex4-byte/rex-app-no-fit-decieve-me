$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'

$root    = 'C:\Users\Jumbo\Desktop\rex app no fit decieve me'
$siteDir = Join-Path $root 'site'
# Mirroring disabled - project no longer mirrors rexai.base44.app
$origin  = ''
$host_   = ''
$ua      = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36'
$logPath = Join-Path $root 'mirror-log.txt'
$log     = New-Object System.Collections.Generic.List[string]

function Log([string]$m) {
  $log.Add($m)
  Write-Host ("[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'), $m)
}

function Ensure-Dir([string]$path) {
  $dir = Split-Path -Parent $path
  if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
}

function Local-Path([string]$urlPath) {
  $clean = $urlPath.Split('?')[0].Split('#')[0]
  $clean = $clean.TrimStart('/')
  if ([string]::IsNullOrWhiteSpace($clean)) { $clean = 'index.html' }
  $clean = $clean -replace '/', '\'
  return (Join-Path $siteDir $clean)
}

function Fetch([string]$url, [bool]$asBytes) {
  for ($i = 1; $i -le 3; $i++) {
    try {
      $r = Invoke-WebRequest -Uri $url -UseBasicParsing -UserAgent $ua -TimeoutSec 60
      if ($asBytes) { return @{ Ok = $true; Status = [int]$r.StatusCode; Bytes = $r.Content } }
      return @{ Ok = $true; Status = [int]$r.StatusCode; Body = $r.Content }
    } catch {
      $code = 0
      try { $code = [int]$_.Exception.Response.StatusCode } catch { $code = 0 }
      if ($i -eq 3) { return @{ Ok = $false; Status = $code } }
      Start-Sleep -Milliseconds 400
    }
  }
  return @{ Ok = $false; Status = 0 }
}

if (Test-Path $siteDir) { Remove-Item $siteDir -Recurse -Force }
New-Item -ItemType Directory -Path $siteDir -Force | Out-Null

$queue    = New-Object System.Collections.Generic.Queue[string]
$seen     = New-Object 'System.Collections.Generic.HashSet[string]'
$assets   = New-Object 'System.Collections.Generic.HashSet[string]'
$external = New-Object 'System.Collections.Generic.HashSet[string]'
$failed   = New-Object 'System.Collections.Generic.HashSet[string]'
$saved    = New-Object 'System.Collections.Generic.HashSet[string]'

function Enqueue([string]$url) {
  if ($seen.Add($url)) { $queue.Enqueue($url) }
}

$reScript = [regex]'<script[^>]+src="([^"]+)"'
$reLink   = [regex]'<link[^>]+href="([^"]+)"'
$reMeta   = [regex]'content="(/[^"]+\.(?:png|jpg|jpeg|webp|svg|ico|gif))"'
$reCssUrl = [regex]'url\(\s*[''"]?([^)''"]+)[''"]?\s*\)'
$reCssImp = [regex]'@import\s+(?:url\()?[''"]([^''"]+)[''"]'
$reJsImp  = [regex]'(?:from\s*|import\s*\(?\s*)[''"](\.{0,2}/[^''"]+)[''"]'
$reMap    = [regex]'//[#@]\s*sourceMappingURL=([^\s]+)'
$reApi    = [regex]'["''](/(?:api|assets)/[^"''\s)]*)["'']'

Enqueue("$origin/")
$isTextRe = '\.(html|css|js|mjs|json|txt|xml|svg|webmanifest)$'

while ($queue.Count -gt 0) {
  $url = $queue.Dequeue()
  $uri = [System.Uri]$url
  if ($uri.Host -ne $host_) { continue }

  $urlPath = $uri.AbsolutePath
  $dest = Local-Path $urlPath
  if (Test-Path $dest) { continue }

  Ensure-Dir $dest
  Log "GET $($uri.PathAndQuery)"

  $lower  = $urlPath.ToLower()
  $isText = ($lower -match $isTextRe) -or ($urlPath -eq '/') -or ($urlPath -eq '')

  if (-not $isText) {
    $res = Fetch $url $true
    if (-not $res.Ok) { Log "  FAIL $($res.Status)"; [void]$failed.Add($url); continue }
    [System.IO.File]::WriteAllBytes($dest, $res.Bytes)
    [void]$saved.Add($urlPath)
    continue
  }

  $res = Fetch $url $false
  if (-not $res.Ok) { Log "  FAIL $($res.Status)"; [void]$failed.Add($url); continue }
  $body = [string]$res.Body
  Set-Content -Path $dest -Value $body -Encoding UTF8 -NoNewline
  [void]$saved.Add($urlPath)

  $refs = New-Object System.Collections.Generic.List[string]
  if ($lower -match '\.html$' -or $urlPath -eq '/') {
    foreach ($m in $reScript.Matches($body)) { $refs.Add($m.Groups[1].Value) }
    foreach ($m in $reLink.Matches($body))   { $refs.Add($m.Groups[1].Value) }
    foreach ($m in $reMeta.Matches($body))   { $refs.Add($m.Groups[1].Value) }
  }
  if ($lower -match '\.css$') {
    foreach ($m in $reCssUrl.Matches($body)) { $refs.Add($m.Groups[1].Value) }
    foreach ($m in $reCssImp.Matches($body)) { $refs.Add($m.Groups[1].Value) }
  }
  if ($lower -match '\.(js|mjs)$') {
    foreach ($m in $reJsImp.Matches($body)) { $refs.Add($m.Groups[1].Value) }
    foreach ($m in $reMap.Matches($body))   { $refs.Add($m.Groups[1].Value) }
    foreach ($m in $reApi.Matches($body))   { $refs.Add($m.Groups[1].Value) }
  }
  if ($lower -match '\.(json|webmanifest)$') {
    foreach ($m in $reMeta.Matches($body))   { $refs.Add($m.Groups[1].Value) }
    foreach ($m in $reLink.Matches($body))   { $refs.Add($m.Groups[1].Value) }
    foreach ($m in $reScript.Matches($body)) { $refs.Add($m.Groups[1].Value) }
  }

  foreach ($raw in $refs) {
    if ([string]::IsNullOrWhiteSpace($raw)) { continue }
    $r = $raw.Trim()
    if ($r -match '^(data:|mailto:|tel:|javascript:|#|about:)') { continue }
    $abs = $null
    try { $abs = (New-Object System.Uri($uri, $r)).GetLeftPart([System.UriPartial]::Path) } catch { continue }
    $absUri = [System.Uri]$abs
    if ($absUri.Host -ne $host_) { [void]$external.Add($abs); continue }
    [void]$assets.Add($absUri.AbsolutePath)
    Enqueue $abs
  }
}

Log ''
Log "SAVED: $($saved.Count)"
Log "EXTERNAL: $($external.Count)"
Log "FAILED: $($failed.Count)"

$report = @()
$report += '=== EXTERNAL (kept pointing at the web) ==='
$report += ($external | Sort-Object)
$report += ''
$report += '=== FAILED ==='
$report += ($failed | Sort-Object)
$report += ''
$report += '=== SAVED PATHS ==='
$report += ($saved | Sort-Object)
Set-Content -Path (Join-Path $root 'mirror-report.txt') -Value ($report -join "`r`n") -Encoding UTF8
Set-Content -Path $logPath -Value ($log -join "`r`n") -Encoding UTF8
Log 'DONE'
