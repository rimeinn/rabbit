param(
    [Parameter(Mandatory = $true)]
    [string]$OutputDirectory
)

$ErrorActionPreference = "Stop"
$iconsDirectory = Join-Path $PSScriptRoot "../../assets/icons"
$iconNames = @("rabbit", "rabbit-ascii", "rabbit-alt")
$sizes = @(16, 20, 24, 28, 32, 40, 48, 64, 96, 128, 256)
$expectedSizes = ($sizes | ForEach-Object { "{0}x{0}" -f $_ }) -join ","
$stagingPath = Join-Path ([System.IO.Path]::GetTempPath()) ("rabbit-icons-" + [guid]::NewGuid())
$staging = New-Item -ItemType Directory -Path $stagingPath

try {
    foreach ($name in $iconNames) {
        # Each drawing is tuned for its native size. Read the SVGs in numeric order.
        $sources = foreach ($size in $sizes) {
            $source = Join-Path $iconsDirectory "$name/$size.svg"
            if (!(Test-Path -LiteralPath $source -PathType Leaf)) {
                throw "Missing icon source: $source"
            }
            $source
        }

        $outputPath = Join-Path $staging.FullName "$name.ico"
        & magick -background transparent @sources -alpha on -type TrueColorAlpha -depth 8 -adjoin $outputPath
        if ($LASTEXITCODE -ne 0) {
            throw "ImageMagick failed to build $name.ico (exit $LASTEXITCODE)."
        }

        # Check the actual ICO frames, including the 256 px entry.
        $frames = & magick identify -format "%wx%h\n" $outputPath
        $actualSizes = $frames -join ","
        if ($LASTEXITCODE -ne 0 -or $actualSizes -ne $expectedSizes) {
            throw "Invalid frames in $name.ico. Expected $expectedSizes. Got $actualSizes"
        }
        Write-Host "Built $name.ico at $expectedSizes"
    }

    # Publish only after all three states pass validation.
    New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
    foreach ($name in $iconNames) {
        Copy-Item -LiteralPath (Join-Path $staging.FullName "$name.ico") -Destination $OutputDirectory -Force
    }
} finally {
    if ($staging.FullName -eq $stagingPath) {
        Remove-Item -LiteralPath $staging.FullName -Recurse -Force
    }
}
