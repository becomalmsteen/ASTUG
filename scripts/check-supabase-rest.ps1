# Valida se a API REST do Supabase (PostgREST) responde na URL pública.
# Uso: .\scripts\check-supabase-rest.ps1 -BaseUrl "https://seu-host" -AnonKey "eyJ..."
# Esperado: HTTP 200 em GET /rest/v1/ com corpo JSON.
# PGRST002 / 503: PostgREST não consegue falar com PostgreSQL — corrigir stack na VPS.
# 401: chave errada, JWT expirado (anon é JWT), ou JWT_SECRET do PostgREST diferente do Auth.

param(
  [Parameter(Mandatory = $true)]
  [string]$BaseUrl,

  [Parameter(Mandatory = $false)]
  [string]$AnonKey = ""
)

$ErrorActionPreference = "Stop"
$u = $BaseUrl.TrimEnd('/')

function Get-JwtPayloadObject {
  param([string]$Jwt)
  if ([string]::IsNullOrWhiteSpace($Jwt)) { return $null }
  $parts = $Jwt.Split('.')
  if ($parts.Length -lt 2) { return $null }
  $payload = $parts[1]
  $pad = (4 - ($payload.Length % 4)) % 4
  if ($pad -gt 0) { $payload += ('=' * $pad) }
  $payload = $payload.Replace('-', '+').Replace('_', '/')
  try {
    $bytes = [Convert]::FromBase64String($payload)
    $json = [System.Text.Encoding]::UTF8.GetString($bytes)
    return $json | ConvertFrom-Json
  }
  catch {
    return $null
  }
}

function Show-JwtExpiryHint {
  param([string]$Jwt)
  $p = Get-JwtPayloadObject -Jwt $Jwt
  if ($null -eq $p -or $null -eq $p.exp) { return }
  $expUtc = [DateTimeOffset]::FromUnixTimeSeconds([long]$p.exp).UtcDateTime
  $nowUtc = [DateTimeOffset]::UtcNow.UtcDateTime
  Write-Host "JWT anon: exp UTC $expUtc" -ForegroundColor DarkGray
  if ($nowUtc -gt $expUtc) {
    Write-Host 'Este JWT anon parece EXPIRADO. Copie uma chave anon nova (Studio, Settings, API, ou ficheiros do stack) e atualize SUPABASE_ANON_KEY no .env.' -ForegroundColor Yellow
  }
}

function Read-WebExceptionBody {
  param($Exception)
  if ($null -eq $Exception) { return $null }
  $resp = $null
  if ($Exception.PSObject.Properties.Name -contains 'Response') {
    $resp = $Exception.Response
  }
  elseif ($Exception -is [System.Net.WebException]) {
    $resp = $Exception.Response
  }
  if ($null -eq $resp) { return $null }
  try {
    $stream = $resp.GetResponseStream()
    if ($null -eq $stream) { return $null }
    $reader = New-Object System.IO.StreamReader($stream)
    return $reader.ReadToEnd()
  }
  catch {
    return $null
  }
}

Write-Host "GET $u/rest/v1/ ..."
try {
  $h = @{ }
  if ($AnonKey) {
    $h['apikey'] = $AnonKey
    $h['Authorization'] = "Bearer $AnonKey"
  }
  $r = Invoke-WebRequest -Uri "$u/rest/v1/" -Headers $h -Method Get -TimeoutSec 25 -UseBasicParsing
  Write-Host "OK HTTP $($r.StatusCode)" -ForegroundColor Green
  if ($r.Content.Length -lt 500) { Write-Host $r.Content }
}
catch {
  Write-Host "Falha: $($_.Exception.Message)" -ForegroundColor Red
  $status = $null
  if ($_.Exception.Response) {
    $status = [int]$_.Exception.Response.StatusCode.value__
    Write-Host "Status: $status"
  }
  $body = $null
  if ($_.ErrorDetails -and $_.ErrorDetails.Message) {
    $body = $_.ErrorDetails.Message
  }
  if (-not $body) {
    $body = Read-WebExceptionBody -Exception $_.Exception
  }
  if ($body) {
    Write-Host "Corpo:" -ForegroundColor DarkGray
    Write-Host $body
  }
  if ($status -eq 401 -and $AnonKey) {
    Write-Host ""
    Write-Host 'Dicas 401: chave anon errada ou de outro projeto; JWT expirado (veja exp abaixo); em self-hosted, JWT_SECRET do PostgREST/Auth desalinhado apos rotacao.' -ForegroundColor Yellow
    Show-JwtExpiryHint -Jwt $AnonKey
  }
  if ($status -eq 404) {
    Write-Host 'Dica 404: proxy/Kong sem rota /rest/v1/ ou SUPABASE_URL aponta para o servico errado (use o gateway API, nao so Postgres).' -ForegroundColor Yellow
  }
  if ($status -eq 502 -or $status -eq 503) {
    Write-Host 'Dica 502/503: PostgREST nao alcanca o PostgreSQL (PGRST002): URI/senha/rede entre contentores ou DB ainda nao saudavel.' -ForegroundColor Yellow
  }
  exit 1
}
