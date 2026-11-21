$ErrorActionPreference = 'Continue'
$root = 'C:\Users\Jumbo\Desktop\rex app no fit decieve me'
$out = Join-Path $root 'probe-report.txt'
$lines = @()

try {
  # Probe disabled - project no longer probes rexai.base44.app
  $resp = $null
  $lines += "STATUS: $($resp.StatusCode)"
  $html = $resp.Content
  $lines += "HTML LENGTH: $($html.Length)"
  Set-Content -Path (Join-Path $root 'raw_index.html') -Value $html -Encoding UTF8
  $lines += '---HTML HEAD---'
  $lines += $html.Substring(0, [Math]::Min(4000, $html.Length))
} catch {
  $lines += "ERROR: $($_.Exception.Message)"
}

Set-Content -Path $out -Value ($lines -join "`r`n") -Encoding UTF8
Write-Output "wrote $out"
