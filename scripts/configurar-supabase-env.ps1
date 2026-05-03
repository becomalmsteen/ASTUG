param(
  [Parameter(Mandatory = $false)]
  [string]$SupabaseUrl,

  # URLs diferentes por app (ex.: 2 Supabase na mesma VPS, cada um com subdomínio próprio).
  [Parameter(Mandatory = $false)]
  [string]$SupabaseUrlMotorista,

  [Parameter(Mandatory = $false)]
  [string]$SupabaseUrlAluno,

  [Parameter(Mandatory = $false)]
  [string]$SupabaseAnonKey,

  [Parameter(Mandatory = $false)]
  [string]$SupabaseAnonKeyMotorista,

  [Parameter(Mandatory = $false)]
  [string]$SupabaseAnonKeyAluno,

  [Parameter(Mandatory = $false)]
  [string]$GoogleWebClientId
)

$ErrorActionPreference = "Stop"

function Require([string]$value, [string]$name) {
  if ([string]::IsNullOrWhiteSpace($value)) {
    throw "Parametro obrigatorio ausente: $name"
  }
}

# URLs: pode ser uma so (-SupabaseUrl) ou uma por app (-SupabaseUrlMotorista / -SupabaseUrlAluno).
if ([string]::IsNullOrWhiteSpace($SupabaseUrlMotorista) -and [string]::IsNullOrWhiteSpace($SupabaseUrlAluno)) {
  if ([string]::IsNullOrWhiteSpace($SupabaseUrl)) {
    $SupabaseUrl = Read-Host "SUPABASE_URL (ex: https://api-projeto.seudominio.com — mesma URL nos dois apps)"
  }
} else {
  if ([string]::IsNullOrWhiteSpace($SupabaseUrlMotorista) -or [string]::IsNullOrWhiteSpace($SupabaseUrlAluno)) {
    if ([string]::IsNullOrWhiteSpace($SupabaseUrl)) {
      $SupabaseUrl = Read-Host "SUPABASE_URL (fallback para o app que nao tiver URL dedicada)"
    }
  }
}

# Chave anon: uma so ou uma por instancia Supabase.
if ([string]::IsNullOrWhiteSpace($SupabaseAnonKeyMotorista) -and [string]::IsNullOrWhiteSpace($SupabaseAnonKeyAluno)) {
  if ([string]::IsNullOrWhiteSpace($SupabaseAnonKey)) {
    $SupabaseAnonKey = Read-Host "SUPABASE_ANON_KEY (chave anon)"
  }
} else {
  if ([string]::IsNullOrWhiteSpace($SupabaseAnonKeyMotorista) -or [string]::IsNullOrWhiteSpace($SupabaseAnonKeyAluno)) {
    if ([string]::IsNullOrWhiteSpace($SupabaseAnonKey)) {
      $SupabaseAnonKey = Read-Host "SUPABASE_ANON_KEY (fallback para o app sem chave dedicada)"
    }
  }
}

if ([string]::IsNullOrWhiteSpace($GoogleWebClientId)) {
  $GoogleWebClientId = Read-Host "GOOGLE_WEB_CLIENT_ID"
}

Require $GoogleWebClientId "GoogleWebClientId"

$urlMotorista = if (-not [string]::IsNullOrWhiteSpace($SupabaseUrlMotorista)) { $SupabaseUrlMotorista } else { $SupabaseUrl }
$urlAluno = if (-not [string]::IsNullOrWhiteSpace($SupabaseUrlAluno)) { $SupabaseUrlAluno } else { $SupabaseUrl }

Require $urlMotorista "SupabaseUrl ou SupabaseUrlMotorista"
Require $urlAluno "SupabaseUrl ou SupabaseUrlAluno"

$keyMotorista = if (-not [string]::IsNullOrWhiteSpace($SupabaseAnonKeyMotorista)) { $SupabaseAnonKeyMotorista } else { $SupabaseAnonKey }
$keyAluno = if (-not [string]::IsNullOrWhiteSpace($SupabaseAnonKeyAluno)) { $SupabaseAnonKeyAluno } else { $SupabaseAnonKey }

Require $keyMotorista "SupabaseAnonKey ou SupabaseAnonKeyMotorista"
Require $keyAluno "SupabaseAnonKey ou SupabaseAnonKeyAluno"

if ($urlMotorista -ne $urlAluno -and $keyMotorista -eq $keyAluno) {
  Write-Warning "URLs diferentes mas a mesma SUPABASE_ANON_KEY nos dois apps. Cada instancia self-hosted tem anon key propria; use -SupabaseAnonKeyMotorista e -SupabaseAnonKeyAluno se for o caso."
}

function WarnIfNotHttps([string]$url) {
  if ($url -notmatch "^https://") {
    Write-Warning "URL nao parece HTTPS ($url). Para APK em producao, HTTPS com certificado valido e fortemente recomendado."
  }
}
WarnIfNotHttps $urlMotorista
WarnIfNotHttps $urlAluno

function BuildEnvContent([string]$url, [string]$anonKey) {
  $pairs = @(
    "SUPABASE_URL=$url"
    "SUPABASE_ANON_KEY=$anonKey"
    "GOOGLE_WEB_CLIENT_ID=$GoogleWebClientId"
  )
  return ($pairs -join "`r`n") + "`r`n"
}

$map = @(
  @{ Path = (Join-Path $PSScriptRoot "..\motorista_app\.env"); Content = (BuildEnvContent $urlMotorista $keyMotorista) }
  @{ Path = (Join-Path $PSScriptRoot "..\aluno_app\.env"); Content = (BuildEnvContent $urlAluno $keyAluno) }
)

foreach ($item in $map) {
  $t = $item.Path
  $dir = Split-Path $t -Parent
  if (-not (Test-Path $dir)) {
    throw "Diretorio nao encontrado: $dir"
  }

  $backup = "$t.bak"
  if (Test-Path $t) {
    Copy-Item $t $backup -Force
    Write-Output "Backup criado: $backup"
  }

  Set-Content -Path $t -Value $item.Content -Encoding UTF8
  Write-Output "Escrito: $t"
}

Write-Output ""
Write-Output "OK. Nao comite os arquivos .env. Use .env.example como modelo."

