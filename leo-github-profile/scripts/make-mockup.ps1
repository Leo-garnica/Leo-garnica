param(
    [Parameter(Mandatory = $true)]
    [string]$InputPath,

    [Parameter(Mandatory = $true)]
    [string]$OutputPath,

    [string]$Label = "app.vercel.app",

    [ValidateSet("browser", "app")]
    [string]$Mode = "browser",

    [string]$AccentHex = "#38bdf8",

    [int]$ContentWidth = 1200,

    [int]$ContentHeight = 760,

    [int]$TrimTop = 0,

    [int]$TrimRight = 0
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

Add-Type -AssemblyName System.Drawing

function New-RoundedRectPath {
    param(
        [float]$X,
        [float]$Y,
        [float]$Width,
        [float]$Height,
        [float]$Radius
    )
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $d = $Radius * 2
    $path.AddArc($X, $Y, $d, $d, 180, 90)
    $path.AddArc($X + $Width - $d, $Y, $d, $d, 270, 90)
    $path.AddArc($X + $Width - $d, $Y + $Height - $d, $d, $d, 0, 90)
    $path.AddArc($X, $Y + $Height - $d, $d, $d, 90, 90)
    $path.CloseFigure()
    return $path
}

function Convert-HexToColor {
    param([string]$Hex, [int]$Alpha = 255)
    $clean = $Hex.TrimStart('#')
    $r = [Convert]::ToInt32($clean.Substring(0, 2), 16)
    $g = [Convert]::ToInt32($clean.Substring(2, 2), 16)
    $b = [Convert]::ToInt32($clean.Substring(4, 2), 16)
    return [System.Drawing.Color]::FromArgb($Alpha, $r, $g, $b)
}

# Dimensions (crisp 2x+ resolution for GitHub README cards)
$contentW = $ContentWidth
$contentH = $ContentHeight
$barH = 44
$pad = 24
$winW = $contentW
$winH = $barH + $contentH
$canvasW = $winW + ($pad * 2)
$canvasH = $winH + ($pad * 2)
$outerRadius = 20
$winRadius = 12

$src = [System.Drawing.Image]::FromFile((Resolve-Path $InputPath).Path)
$bmp = New-Object System.Drawing.Bitmap($canvasW, $canvasH, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g = [System.Drawing.Graphics]::FromImage($bmp)

try {
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
    $g.Clear([System.Drawing.Color]::Transparent)

    # 1. Outer rounded card backdrop (looks clean on both GitHub Dark & Light themes)
    $outerPath = New-RoundedRectPath -X 0 -Y 0 -Width ($canvasW - 1) -Height ($canvasH - 1) -Radius $outerRadius
    $g.SetClip($outerPath)

    $bgRect = New-Object System.Drawing.Rectangle(0, 0, $canvasW, $canvasH)
    $bgBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
        $bgRect,
        (Convert-HexToColor "#1b2230"),
        (Convert-HexToColor "#0d1117"),
        135.0
    )
    $g.FillRectangle($bgBrush, $bgRect)
    $bgBrush.Dispose()

    # Subtle radial accent glow in top-right corner
    $glowPath = New-Object System.Drawing.Drawing2D.GraphicsPath
    $glowPath.AddEllipse($canvasW - 460, -220, 680, 520)
    $glowBrush = New-Object System.Drawing.Drawing2D.PathGradientBrush($glowPath)
    $glowBrush.CenterColor = Convert-HexToColor $AccentHex 34
    $glowBrush.SurroundColors = @([System.Drawing.Color]::FromArgb(0, 0, 0, 0))
    $g.FillPath($glowBrush, $glowPath)
    $glowBrush.Dispose()
    $glowPath.Dispose()

    # 2. Soft drop shadow under window
    for ($i = 5; $i -ge 1; $i--) {
        $spread = $i * 3
        $alpha = [int](26 - ($i * 4))
        $shadowPath = New-RoundedRectPath -X ($pad - $spread + 2) -Y ($pad - $spread + 6) -Width ($winW + $spread * 2 - 4) -Height ($winH + $spread * 2 - 4) -Radius ($winRadius + 3)
        $shadowBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb($alpha, 0, 0, 0))
        $g.FillPath($shadowBrush, $shadowPath)
        $shadowBrush.Dispose()
        $shadowPath.Dispose()
    }

    # 3. Window container clip
    $winPath = New-RoundedRectPath -X $pad -Y $pad -Width $winW -Height $winH -Radius $winRadius
    $g.SetClip($winPath)

    # Window top bar
    $barBrush = New-Object System.Drawing.SolidBrush((Convert-HexToColor "#161b22"))
    $g.FillRectangle($barBrush, $pad, $pad, $winW, $barH)
    $barBrush.Dispose()

    # Traffic light buttons
    $dotColors = @("#ff5f56", "#ffbd2e", "#27c93f")
    $dotY = $pad + [int](($barH - 12) / 2)
    for ($d = 0; $d -lt 3; $d++) {
        $dotX = $pad + 18 + ($d * 20)
        $dotBrush = New-Object System.Drawing.SolidBrush((Convert-HexToColor $dotColors[$d]))
        $g.FillEllipse($dotBrush, $dotX, $dotY, 12, 12)
        $dotBrush.Dispose()
    }

    # Center URL pill (browser) or clean window title (app)
    $font = New-Object System.Drawing.Font("Segoe UI", 11.5, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Point)
    $sf = New-Object System.Drawing.StringFormat
    $sf.Alignment = [System.Drawing.StringAlignment]::Center
    $sf.LineAlignment = [System.Drawing.StringAlignment]::Center
    $sf.Trimming = [System.Drawing.StringTrimming]::EllipsisCharacter

    if ($Mode -eq "browser") {
        $pillW = 460
        $pillH = 26
        $pillX = $pad + [int](($winW - $pillW) / 2)
        $pillY = $pad + [int](($barH - $pillH) / 2)
        $pillPath = New-RoundedRectPath -X $pillX -Y $pillY -Width $pillW -Height $pillH -Radius 7
        $pillBg = New-Object System.Drawing.SolidBrush((Convert-HexToColor "#0d1117"))
        $pillBorder = New-Object System.Drawing.Pen((Convert-HexToColor "#30363d"), 1.0)
        $g.FillPath($pillBg, $pillPath)
        $g.DrawPath($pillBorder, $pillPath)
        $pillBg.Dispose()
        $pillBorder.Dispose()
        $pillPath.Dispose()

        # Draw tiny padlock + URL centered together
        $textSize = $g.MeasureString($Label, $font)
        $lockW = 10
        $gap = 7
        $totalW = $lockW + $gap + $textSize.Width
        $startX = $pillX + ($pillW - $totalW) / 2

        $lockPen = New-Object System.Drawing.Pen((Convert-HexToColor "#8b949e"), 1.4)
        $lockBrush = New-Object System.Drawing.SolidBrush((Convert-HexToColor "#8b949e"))
        $lockTopY = $pillY + 7
        $g.DrawArc($lockPen, [float]($startX + 1.5), [float]$lockTopY, 6.0, 7.0, 180, 180)
        $g.FillRectangle($lockBrush, [float]$startX, [float]($lockTopY + 5), 9.0, 6.5)
        $lockPen.Dispose()
        $lockBrush.Dispose()

        $textBrush = New-Object System.Drawing.SolidBrush((Convert-HexToColor "#c9d1d9"))
        $textRect = New-Object System.Drawing.RectangleF(([float]($startX + $lockW + $gap - 2)), ([float]$pillY), ([float]($textSize.Width + 6)), ([float]$pillH))
        $sfLeft = New-Object System.Drawing.StringFormat
        $sfLeft.Alignment = [System.Drawing.StringAlignment]::Near
        $sfLeft.LineAlignment = [System.Drawing.StringAlignment]::Center
        $g.DrawString($Label, $font, $textBrush, $textRect, $sfLeft)
        $textBrush.Dispose()
        $sfLeft.Dispose()
    }
    else {
        $titleBrush = New-Object System.Drawing.SolidBrush((Convert-HexToColor "#c9d1d9"))
        $titleRect = New-Object System.Drawing.RectangleF([float]$pad, [float]$pad, [float]$winW, [float]$barH)
        $g.DrawString($Label, $font, $titleBrush, $titleRect, $sf)
        $titleBrush.Dispose()
    }
    $font.Dispose()
    $sf.Dispose()

    # Hairline separator between bar and content
    $sepPen = New-Object System.Drawing.Pen((Convert-HexToColor "#30363d"), 1.0)
    $g.DrawLine($sepPen, $pad, $pad + $barH, $pad + $winW, $pad + $barH)
    $sepPen.Dispose()

    # 4. Draw screenshot cover-fitted cleanly into content area (top-aligned for web hero)
    $usableW = [Math]::Max(1, $src.Width - $TrimRight)
    $usableH = [Math]::Max(1, $src.Height - $TrimTop)
    $srcRatio = $usableW / [double]$usableH
    $dstRatio = $contentW / [double]$contentH

    if ($srcRatio -gt $dstRatio) {
        $cropH = $usableH
        $cropW = [int][Math]::Round($usableH * $dstRatio)
        $cropX = [int](($usableW - $cropW) / 2)
        $cropY = $TrimTop
    }
    else {
        $cropW = $usableW
        $cropH = [int][Math]::Round($usableW / $dstRatio)
        $cropX = 0
        $cropY = $TrimTop
    }

    $srcRect = New-Object System.Drawing.Rectangle($cropX, $cropY, $cropW, $cropH)
    $dstRect = New-Object System.Drawing.Rectangle($pad, ($pad + $barH), $contentW, $contentH)
    $g.DrawImage($src, $dstRect, $srcRect, [System.Drawing.GraphicsUnit]::Pixel)

    # Window subtle crisp border
    $g.SetClip($outerPath)
    $winBorderPen = New-Object System.Drawing.Pen((Convert-HexToColor "#30363d" 220), 1.5)
    $g.DrawPath($winBorderPen, $winPath)
    $winBorderPen.Dispose()
    $winPath.Dispose()

    # Outer subtle border
    $g.ResetClip()
    $outerBorderPen = New-Object System.Drawing.Pen((Convert-HexToColor "#30363d" 160), 1.5)
    $g.DrawPath($outerBorderPen, $outerPath)
    $outerBorderPen.Dispose()
    $outerPath.Dispose()

    $outDir = Split-Path -Parent $OutputPath
    if ($outDir -and -not (Test-Path $outDir)) {
        New-Item -ItemType Directory -Path $outDir -Force | Out-Null
    }
    $bmp.Save($OutputPath, [System.Drawing.Imaging.ImageFormat]::Png)
    Write-Output "Saved mockup: $OutputPath ($($canvasW)x$($canvasH))"
}
finally {
    $g.Dispose()
    $bmp.Dispose()
    $src.Dispose()
}
