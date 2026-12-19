$ErrorActionPreference = 'Stop'
$pagina = Join-Path (Split-Path $PSScriptRoot -Parent) 'noticias.html'
$inicio = '<!-- INICIO_NOTICIAS -->'
$fin = '<!-- FIN_NOTICIAS -->'
$consultas = @('podología', 'podiatría', '"pie diabético"', '"salud de los pies"', '"uña encarnada"')
$noticias = [System.Collections.Generic.List[object]]::new()
$ahora = [DateTimeOffset]::UtcNow

function Obtener-Clave([string]$texto) {
    $normalizado = $texto.ToLowerInvariant().Normalize([Text.NormalizationForm]::FormD)
    return (($normalizado -replace '\p{Mn}', '' -replace '[^\p{L}\p{N}]+', ' ').Trim())
}

foreach ($consulta in $consultas) {
    $url = 'https://news.google.com/rss/search?q=' + [Uri]::EscapeDataString($consulta) + '&hl=es-419&gl=PE&ceid=PE%3Aes-419'
    $canal = $null
    for ($intento = 1; $intento -le 3; $intento++) {
        try {
            $respuesta = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 30 -UserAgent 'Mozilla/5.0 BoletinPodologia/1.0'
            $canal = [xml]$respuesta.Content
            break
        } catch {
            if ($intento -eq 3) { Write-Warning "No se pudo consultar $consulta. $($_.Exception.Message)" }
            else { Start-Sleep -Seconds $intento }
        }
    }
    if ($null -eq $canal) { continue }
    foreach ($elemento in $canal.SelectNodes('/rss/channel/item')) {
        $titulo = [Net.WebUtility]::HtmlDecode([string]$elemento.title).Trim()
        $nodoFuente = $elemento.SelectSingleNode('source')
        $fuente = if ($null -ne $nodoFuente) { [Net.WebUtility]::HtmlDecode($nodoFuente.InnerText).Trim() } else { '' }
        $enlace = ([string]$elemento.link).Trim()
        try { $fecha = [DateTimeOffset]::Parse([string]$elemento.pubDate, [Globalization.CultureInfo]::InvariantCulture).ToUniversalTime() }
        catch { continue }
        if (-not $titulo -or -not $enlace.StartsWith('https://') -or $fecha -gt $ahora.AddDays(1)) { continue }
        if ($titulo -notmatch '(?i)pod[oó]log|podiatr|\bpie(s)?\b|uña(s)? encarnad' -or $titulo -match '(?i)\bpedicura\b|\bmanicura\b|\|\s*licenciad|ilustraci[oó]n editorial|imagen de stock|hero integrado') { continue }
        if (-not $fuente) { $fuente = 'Medio de origen' }
        if ($titulo.EndsWith(' - ' + $fuente)) { $titulo = $titulo.Substring(0, $titulo.Length - $fuente.Length - 3).Trim() }
        $noticias.Add([pscustomobject]@{ titulo = $titulo; fuente = $fuente; enlace = $enlace; fecha = $fecha.ToString('o') })
    }
}

$vistas = [System.Collections.Generic.HashSet[string]]::new()
$edicion = @($noticias | Sort-Object @{Expression='fecha';Descending=$true}, @{Expression='titulo';Descending=$false} | Where-Object { $vistas.Add((Obtener-Clave $_.titulo)) } | Select-Object -First 20)
if ($edicion.Count -lt 20) { throw "Solo se recuperaron $($edicion.Count) noticias únicas. Se conserva la edición anterior." }
$contenido = [IO.File]::ReadAllText($pagina)
$posInicio = $contenido.IndexOf($inicio, [StringComparison]::Ordinal)
$posFin = $contenido.IndexOf($fin, [StringComparison]::Ordinal)
if ($posInicio -lt 0 -or $posFin -le $posInicio) { throw 'No se encontraron los límites de la edición.' }
$bloque = $contenido.Substring($posInicio, $posFin - $posInicio)
$coincidencia = [regex]::Match($bloque, '(?s)<script id="noticias-datos" type="application/json">(.*?)</script>')
if ($coincidencia.Success) {
    $anterior = $coincidencia.Groups[1].Value | ConvertFrom-Json
    $previas = (@($anterior.noticias | ForEach-Object { $_.titulo + "`t" + $_.fuente + "`t" + $_.enlace }) -join "`n")
    $nuevas = (@($edicion | ForEach-Object { $_.titulo + "`t" + $_.fuente + "`t" + $_.enlace }) -join "`n")
    if ($previas -eq $nuevas) { Write-Output 'La edición ya contiene los titulares recientes.'; exit 0 }
}
$datos = [ordered]@{ actualizado = $ahora.ToString('o'); noticias = $edicion }
$json = (ConvertTo-Json -InputObject $datos -Depth 5).Replace('<', '\u003c').Replace('>', '\u003e').Replace('&', '\u0026')
$nuevo = $inicio + "`n  <script id=`"noticias-datos`" type=`"application/json`">`n" + $json + "`n  </script>`n  " + $contenido.Substring($posFin)
[IO.File]::WriteAllText($pagina, $contenido.Substring(0, $posInicio) + $nuevo, [Text.UTF8Encoding]::new($false))
Write-Output 'Se actualizaron las 20 noticias.'
