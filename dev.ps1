<#
  Tareas de desarrollo de la app de Tesorería (Windows PowerShell 5.1 o superior).

  Uso:   .\dev.ps1 <task> [-Device <id>] [-Number <x.y.z>]
  Ayuda: .\dev.ps1
#>
param(
    [ValidateSet('help', 'check', 'deps', 'prepare', 'format', 'analyze', 'test',
        'devices', 'run', 'apk', 'apk-debug', 'install', 'key', 'sign',
        'secret', 'sync', 'version', 'clean', 'all')]
    [string]$Task = 'help',
    [string]$Device = '',
    [string]$Number = ''
)

$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

$Key = Join-Path $PSScriptRoot 'tesoreria.jks'              # como en docs/DEVELOPMENT.md; Git la ignora
$AndroidKey = Join-Path $PSScriptRoot 'android\tesoreria.jks'
$Apk = 'build\app\outputs\flutter-apk\app-release.apk'

# La clave puede estar en la raíz o solo en android\.
function Find-Key {
    foreach ($path in @($Key, $AndroidKey)) {
        if (Test-Path $path) { return $path }
    }
    return $null
}

# Ejecuta un programa y se detiene si falla.
function Execute([string]$Program, [string[]]$Arguments) {
    Write-Host "> $Program $($Arguments -join ' ')" -ForegroundColor Cyan
    & $Program @Arguments
    if ($LASTEXITCODE -ne 0) { throw "Falló: $Program (código $LASTEXITCODE)" }
}

function Find([string]$Name, [string[]]$Alternatives) {
    $cmd = Get-Command $Name -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    foreach ($path in $Alternatives) {
        if (Test-Path $path) { return $path }
    }
    throw "No se encontró '$Name'. Revise que esté instalado y en el PATH."
}

function Install-Dependencies { Execute 'flutter' @('pub', 'get') }

# android/ no se guarda en Git: se crea la primera vez.
function Prepare-Android {
    Execute 'dart' @('tool/app.dart', 'sincronizar')
    Execute 'dart' @('tool/configurar_android.dart')
}

function Analyze { Execute 'flutter' @('analyze', '--no-fatal-infos', '--no-fatal-warnings') }
function Test { Execute 'flutter' @('test') }

function Build-Apk {
    Prepare-Android
    if (-not (Test-Path 'android\key.properties')) {
        Write-Warning 'Sin firma propia: este APK es solo de prueba. Use ".\dev.ps1 key" y ".\dev.ps1 sign".'
    }
    Execute 'flutter' @('build', 'apk', '--release')
    Write-Host "APK: $(Join-Path $PSScriptRoot $Apk)" -ForegroundColor Green
}

switch ($Task) {
    'help' {
        Write-Host @'
Tareas disponibles:
  check         Comprobar la instalación de Flutter (flutter doctor)
  deps          Instalar dependencias
  prepare       Crear y configurar la carpeta android
  format        Formatear el código
  analyze       Buscar errores sin ejecutar
  test          Ejecutar las pruebas
  devices       Listar teléfonos y emuladores
  run           Ejecutar la app (use -Device <id> si hay varios)
  apk           Construir el APK final
  apk-debug     Construir un APK de depuración
  install       Instalar el APK final en el teléfono sin borrar los datos
  key           Crear la clave de firma (una sola vez)
  sign          Conectar la clave con el proyecto
  secret        Copiar la clave en Base64 para GitHub
  sync          Copiar los datos de app.json al resto del proyecto
  version       Preparar una versión para publicar (use -Number 1.1.0)
  clean         Borrar archivos compilados
  all           deps, analyze, test y apk

Primera vez:  check, deps, test, key, sign, apk, install
'@
    }
    'check' { Execute 'flutter' @('doctor', '-v') }
    'deps' { Install-Dependencies }
    'prepare' { Prepare-Android }
    'format' { Execute 'dart' @('format', 'lib', 'test', 'tool') }
    'analyze' { Analyze }
    'test' { Test }
    'devices' { Execute 'flutter' @('devices') }
    'run' {
        Prepare-Android
        $a = @('run')
        if ($Device) { $a += @('-d', $Device) }
        Execute 'flutter' $a
    }
    'apk' { Build-Apk }
    'apk-debug' {
        Prepare-Android
        Execute 'flutter' @('build', 'apk', '--debug')
    }
    'install' {
        # Se usa "adb install -r" porque "flutter install" desinstala antes y borra los datos.
        if (-not (Test-Path $Apk)) { throw 'No hay APK. Ejecute primero ".\dev.ps1 apk".' }
        $adb = Find 'adb' @("$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe")
        $a = @()
        if ($Device) { $a += @('-s', $Device) }
        Execute $adb ($a + @('install', '-r', $Apk))
    }
    'key' {
        $existing = Find-Key
        if ($existing) { throw "La clave ya existe en $existing. No la reemplace." }
        $keytool = Find 'keytool' @("$env:ProgramFiles\Android\Android Studio\jbr\bin\keytool.exe")
        Write-Host 'Use una contraseña solo con letras y números, y anótela.'
        Execute $keytool @('-genkeypair', '-v', '-keystore', $Key, '-keyalg', 'RSA',
            '-keysize', '2048', '-validity', '10000', '-alias', 'tesoreria')
        Write-Host "Copie $Key a un lugar seguro fuera de esta carpeta." -ForegroundColor Yellow
    }
    'sign' {
        $source = Find-Key
        if (-not $source) { throw 'No hay clave. Ejecute primero ".\dev.ps1 key".' }
        Prepare-Android
        if ($source -ne $AndroidKey) { Copy-Item $source $AndroidKey -Force }
        $secure = Read-Host 'Contraseña de la clave' -AsSecureString
        $text = (New-Object System.Net.NetworkCredential('', $secure)).Password
        $text = $text.Replace('\', '\\')
        $lines = @(
            'storeFile=tesoreria.jks',
            "storePassword=$text",
            "keyPassword=$text",
            'keyAlias=tesoreria'
        )
        # Sin BOM: Gradle lee este archivo como ISO-8859-1.
        [IO.File]::WriteAllLines((Join-Path $PSScriptRoot 'android\key.properties'), $lines,
            [Text.Encoding]::GetEncoding(28591))
        Write-Host 'android\key.properties creado. Contiene la contraseña: no lo comparta.'
    }
    'secret' {
        $source = Find-Key
        if (-not $source) { throw 'No hay clave. Ejecute primero ".\dev.ps1 key".' }
        [Convert]::ToBase64String([IO.File]::ReadAllBytes($source)) | Set-Clipboard
        Write-Host 'Copiado. Péguelo en GitHub como KEYSTORE_BASE64 y después copie otra cosa.'
    }
    'sync' { Execute 'dart' @('tool/app.dart', 'sincronizar') }
    'version' {
        if (-not $Number) { throw 'Indique el número: .\dev.ps1 version -Number 1.1.0' }
        Execute 'dart' @('tool/app.dart', 'version', $Number)
    }
    'clean' { Execute 'flutter' @('clean') }
    'all' {
        Install-Dependencies
        Analyze
        Test
        Build-Apk
    }
}
