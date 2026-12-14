# Regenerate launcher and web raster sizes from our Android vector, using Windows WPF.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationCore, WindowsBase
$repo = Split-Path $PSScriptRoot -Parent
$res = Join-Path $repo 'android/app/src/main/res'
[xml]$source = Get-Content (Join-Path $res 'drawable/restaurant_mark.xml') -Raw
function Write-RestaurantIcon([string]$path, [int]$size, [double]$zoom, [bool]$transparent = $false) {
    $visual = [Windows.Media.DrawingVisual]::new()
    $canvas = $visual.RenderOpen()
    $canvas.PushTransform([Windows.Media.ScaleTransform]::new($size/108, $size/108))
    if (!$transparent) {
        $canvas.DrawRectangle([Windows.Media.BrushConverter]::new().ConvertFromString('#141513'),$null,[Windows.Rect]::new(0,0,108,108))
    }
    $canvas.PushTransform([Windows.Media.ScaleTransform]::new($zoom,$zoom,54,48))
    $canvas.PushTransform([Windows.Media.TranslateTransform]::new(0,6/$zoom))
    foreach ($shape in $source.vector.path) {
        $brush = [Windows.Media.BrushConverter]::new().ConvertFromString($shape.fillColor)
        $canvas.DrawGeometry($brush,$null,[Windows.Media.Geometry]::Parse($shape.pathData))
    }
    $canvas.Close()
    $image = [Windows.Media.Imaging.RenderTargetBitmap]::new($size,$size,96,96,[Windows.Media.PixelFormats]::Pbgra32)
    $image.Render($visual)
    $encoder = [Windows.Media.Imaging.PngBitmapEncoder]::new()
    $encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($image))
    $stream = [IO.File]::Create((Join-Path $repo $path))
    try { $encoder.Save($stream) } finally { $stream.Dispose() }
}
foreach ($density in @{mdpi=48;hdpi=72;xhdpi=96;xxhdpi=144;xxxhdpi=192}.GetEnumerator()) {
    Write-RestaurantIcon "android/app/src/main/res/mipmap-$($density.Key)/ic_launcher.png" $density.Value 1.28
}
foreach ($size in 192,512) {
    Write-RestaurantIcon "web/icons/Icon-$size.png" $size 1.28
    Write-RestaurantIcon "web/icons/Icon-maskable-$size.png" $size 1.07
}
Write-RestaurantIcon 'web/favicon.png' 48 1.42
Write-RestaurantIcon 'assets/images/restaurant-mark.png' 256 1.55 $true
