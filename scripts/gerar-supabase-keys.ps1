param(
  [Parameter(Mandatory = $true)]
  [string]$JwtSecret,

  [int]$YearsValid = 10
)

$ErrorActionPreference = "Stop"

function ConvertTo-Base64Url([byte[]]$bytes) {
  $b64 = [Convert]::ToBase64String($bytes)
  return $b64.TrimEnd('=').Replace('+', '-').Replace('/', '_')
}

function New-SupabaseJwt([string]$role, [string]$secret, [int]$years) {
  $header  = @{ alg = "HS256"; typ = "JWT" } | ConvertTo-Json -Compress
  $iat     = [int][double]::Parse((Get-Date -UFormat %s))
  $exp     = $iat + ($years * 365 * 24 * 3600)
  $payload = @{ iss = "supabase"; role = $role; iat = $iat; exp = $exp } | ConvertTo-Json -Compress

  $utf8      = [System.Text.Encoding]::UTF8
  $h64       = ConvertTo-Base64Url $utf8.GetBytes($header)
  $p64       = ConvertTo-Base64Url $utf8.GetBytes($payload)
  $toSign    = "$h64.$p64"

  $hmac      = New-Object System.Security.Cryptography.HMACSHA256
  $hmac.Key  = $utf8.GetBytes($secret)
  $sig       = $hmac.ComputeHash($utf8.GetBytes($toSign))
  $s64       = ConvertTo-Base64Url $sig

  return "$toSign.$s64"
}

$anon    = New-SupabaseJwt "anon"         $JwtSecret $YearsValid
$service = New-SupabaseJwt "service_role" $JwtSecret $YearsValid

Write-Output ""
Write-Output "=== Cole no .env do stack Supabase e reinicie os containers ==="
Write-Output ""
Write-Output "ANON_KEY=`"$anon`""
Write-Output ""
Write-Output "SERVICE_ROLE_KEY=`"$service`""
Write-Output ""
Write-Output "Validade: $YearsValid anos."
