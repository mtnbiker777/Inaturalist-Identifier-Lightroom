<#
.SYNOPSIS
    Identifies wildlife species in an image using the iNaturalist Computer Vision API.
.EXAMPLE
    .\Get-iNatID.ps1 -ImagePath "C:\Photos\gull.jpg"
    .\Get-iNatID.ps1 "C:\Photos\gull.jpg" -NoScientificName -CopyTop
#>
param(
    [Parameter(Mandatory = $true, Position = 0)]
    [string]$ImagePath,

    [switch]$NoScientificName,
    [switch]$CopyTop,
    [double]$MinScore = 5.0
)

$ErrorActionPreference = "Stop"

# 1. Validate input image
if (-not (Test-Path -LiteralPath $ImagePath)) {
    throw "Image file not found: $ImagePath"
}
$resolvedImage = (Resolve-Path -LiteralPath $ImagePath).Path

# 2. Load and validate token from Downloads\inat_api_token.txt
$downloadsPath = (New-Object -ComObject Shell.Application).NameSpace('shell:Downloads').Self.Path
$tokenFile = Join-Path $downloadsPath "inat_api_token.txt"

if (-not (Test-Path -LiteralPath $tokenFile)) {
    throw "Token file not found at: $tokenFile"
}

$tokenAge = (Get-Date) - (Get-Item -LiteralPath $tokenFile).LastWriteTime
if ($tokenAge.TotalHours -gt 24) {
    Write-Warning "Token in $tokenFile is $([math]::Round($tokenAge.TotalHours, 1)) hours old (>24h) and may be expired."
}

$token = (Get-Content -LiteralPath $tokenFile -Raw).Trim()
if ([string]::IsNullOrWhiteSpace($token)) {
    throw "Token file is empty: $tokenFile"
}

# 3. Resize image to max 1024x1024 JPEG in temp (mirrors export_photo_to_tempo.lua)
Add-Type -AssemblyName System.Drawing
$tempJpg = Join-Path ([System.IO.Path]::GetTempPath()) "inat_tempo_$([guid]::NewGuid().ToString('N')).jpg"

try {
    $srcImg = [System.Drawing.Image]::FromFile($resolvedImage)
    try {
        $maxDim = 1024
        $scale = [Math]::Min(1.0, [Math]::Min($maxDim / $srcImg.Width, $maxDim / $srcImg.Height))
        $newW = [int][Math]::Round($srcImg.Width * $scale)
        $newH = [int][Math]::Round($srcImg.Height * $scale)

        $bmp = New-Object System.Drawing.Bitmap($newW, $newH)
        try {
            $gfx = [System.Drawing.Graphics]::FromImage($bmp)
            $gfx.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            $gfx.DrawImage($srcImg, 0, 0, $newW, $newH)
            $gfx.Dispose()

            # Preserve EXIF metadata (Date/GPS) so iNaturalist uses location & seasonality
            foreach ($prop in $srcImg.PropertyItems) {
                try { $bmp.SetPropertyItem($prop) } catch {}
            }

            $jpegCodec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() |
                Where-Object { $_.MimeType -eq 'image/jpeg' }
            $encParams = New-Object System.Drawing.Imaging.EncoderParameters(1)
            $encParams.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter(
                [System.Drawing.Imaging.Encoder]::Quality, 90L
            )
            $bmp.Save($tempJpg, $jpegCodec, $encParams)
        }
        finally {
            $bmp.Dispose()
        }
    }
    finally {
        $srcImg.Dispose()
    }

    # 4. POST multipart/form-data to iNaturalist Computer Vision API
    $headers = @{
        "Authorization" = "Bearer $token"
        "User-Agent"    = "WindowsPowerShelliNatID/1.0"
        "Accept"        = "application/json"
    }

    $response = Invoke-RestMethod `
        -Uri "https://api.inaturalist.org/v1/computervision/score_image" `
        -Method Post `
        -Headers $headers `
        -Form @{ image = Get-Item -LiteralPath $tempJpg }

    # 5. Filter and format predictions
    $matches = foreach ($r in $response.results) {
        $score = [double]$r.combined_score
        if ($score -lt $MinScore) { continue }

        $common = $r.taxon.preferred_common_name
        $latin  = $r.taxon.name

        if ([string]::IsNullOrWhiteSpace($common)) {
            $formattedName = $latin
        }
        elseif ($NoScientificName) {
            $formattedName = $common
        }
        else {
            $formattedName = "$common ($latin)"
        }

        [PSCustomObject]@{
            Species        = $formattedName
            CommonName     = $common
            ScientificName = $latin
            ConfidencePct  = [math]::Round($score, 1)
        }
    }

    if (-not $matches) {
        Write-Host "No species recognized above $MinScore%." -ForegroundColor Yellow
        exit 0
    }

    if ($CopyTop) {
        $matches[0].Species | Set-Clipboard
    }

    $matches
}
finally {
    if (Test-Path -LiteralPath $tempJpg) {
        Remove-Item -LiteralPath $tempJpg -Force -ErrorAction SilentlyContinue
    }
}