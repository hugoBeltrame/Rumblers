param([string]$liste)
Add-Type -AssemblyName System.Drawing
foreach($l in (Get-Content $liste -Encoding UTF8)){ if(-not $l){continue}
 $c=$l.Split('|'); $t=[int]$c[1]; $w=1240; $h=[int]($t*1.6)
 $b=New-Object Drawing.Bitmap $w,$h; $g=[Drawing.Graphics]::FromImage($b); $g.Clear([Drawing.Color]::Black); $g.SmoothingMode='AntiAlias'; $g.TextRenderingHint='AntiAlias'
 $p=New-Object Drawing.StringFormat([Drawing.StringFormat]::GenericTypographic); $p.Alignment='Center'; $p.LineAlignment='Center'; $p.FormatFlags='NoWrap'
 do { $f=New-Object Drawing.Font('Arial Black',$t,[Drawing.FontStyle]::Regular,[Drawing.GraphicsUnit]::Pixel); $m=$g.MeasureString($c[2],$f,5000,$p); $t=[int]($t*0.96) } while($m.Width -gt 960)
 $g.DrawString($c[2],$f,[Drawing.Brushes]::White,(New-Object Drawing.RectangleF 0,0,$w,$h),$p); $b.Save($c[0]); $g.Dispose() }
