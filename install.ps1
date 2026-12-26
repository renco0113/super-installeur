# Super Installeur - prototype 0.1.0
# Windows PowerShell 5.1 / Windows 10-11
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$base = Split-Path -Parent $MyInvocation.MyCommand.Path
$configPath = Join-Path $base "config\apps.json"
$orderPath = Join-Path $base "config\order.json"
$apps = @(Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json)
$order = @(Get-Content -LiteralPath $orderPath -Raw -Encoding UTF8 | ConvertFrom-Json)
$script:items = New-Object System.Collections.ArrayList
$script:running = @{}
$script:parallelLimit = 1

foreach ($id in $order) {
    $app = $apps | Where-Object { $_.id -eq $id } | Select-Object -First 1
    if ($app) { [void]$script:items.Add([pscustomobject]@{ App=$app; Status="En attente"; Process=$null; Started=$false; Row=$null }) }
}

$bg = [Drawing.Color]::FromArgb(18,22,20)
$panel = [Drawing.Color]::FromArgb(29,36,32)
$green = [Drawing.Color]::FromArgb(100,220,140)
$form = New-Object Windows.Forms.Form
$form.Text = "Super Installeur"
$form.Size = New-Object Drawing.Size(1040,760)
$form.MinimumSize = New-Object Drawing.Size(900,620)
$form.StartPosition = "CenterScreen"
$form.BackColor = $bg
$form.ForeColor = [Drawing.Color]::White
$form.Font = New-Object Drawing.Font("Segoe UI",9)

$header = New-Object Windows.Forms.Panel
$header.Dock="Top"; $header.Height=78; $header.BackColor=$panel
$form.Controls.Add($header)
$heading = New-Object Windows.Forms.Label
$heading.Text="SUPER INSTALLEUR"; $heading.Font=New-Object Drawing.Font("Segoe UI",20,[Drawing.FontStyle]::Bold)
$heading.ForeColor=$green; $heading.AutoSize=$true; $heading.Location=New-Object Drawing.Point(22,12)
$header.Controls.Add($heading)
$sub = New-Object Windows.Forms.Label
$sub.Text="Ta file d'attente Windows, sous ton contrôle."; $sub.AutoSize=$true; $sub.ForeColor=[Drawing.Color]::Gainsboro
$sub.Location=New-Object Drawing.Point(25,49); $header.Controls.Add($sub)

$topActions = New-Object Windows.Forms.FlowLayoutPanel
$topActions.Dock="Top"; $topActions.Height=48; $topActions.Padding=New-Object Windows.Forms.Padding(14,7,0,0)
$topActions.BackColor=$bg; $form.Controls.Add($topActions)
$queuePanel = New-Object Windows.Forms.FlowLayoutPanel
$queuePanel.Dock="Fill"; $queuePanel.FlowDirection="TopDown"; $queuePanel.WrapContents=$false
$queuePanel.AutoScroll=$true; $queuePanel.Padding=New-Object Windows.Forms.Padding(12)
$queuePanel.BackColor=$bg; $form.Controls.Add($queuePanel)
$footer = New-Object Windows.Forms.Panel
$footer.Dock="Bottom"; $footer.Height=92; $footer.BackColor=$panel; $form.Controls.Add($footer)
$legend = New-Object Windows.Forms.Label
$legend.Text="● Orange : en cours     ● Vert : terminé     ● Rouge : arrêté / échec     ● Violet : action ou connexion requise"
$legend.ForeColor=[Drawing.Color]::WhiteSmoke; $legend.AutoSize=$true; $legend.Location=New-Object Drawing.Point(18,15)
$footer.Controls.Add($legend)
$hint = New-Object Windows.Forms.Label
$hint.Text="Par défaut : une installation à la fois. Utilise « Lancer en parallèle » pour autoriser jusqu'à 2 tâches."
$hint.ForeColor=[Drawing.Color]::Silver; $hint.AutoSize=$true; $hint.Location=New-Object Drawing.Point(18,43)
$footer.Controls.Add($hint)

function New-UiButton($text,$width=110) {
    $b=New-Object Windows.Forms.Button
    $b.Text=$text; $b.Width=$width; $b.Height=30; $b.FlatStyle="Flat"
    $b.FlatAppearance.BorderColor=[Drawing.Color]::FromArgb(75,130,90)
    $b.BackColor=[Drawing.Color]::FromArgb(43,65,50); $b.ForeColor=[Drawing.Color]::White
    $b.Margin=New-Object Windows.Forms.Padding(5,0,5,0)
    return $b
}
function Set-ItemStatus($item,$status) {
    $item.Status=$status
    if ($item.Row) {
        $item.Row.Controls["status"].Text=$status
        switch -Regex ($status) {
            'Téléchargement|Installation en cours' { $item.Row.Controls["status"].ForeColor=[Drawing.Color]::Orange }
            '^Terminé$' { $item.Row.Controls["status"].ForeColor=$green }
            'Erreur|Arrêté|Annulé' { $item.Row.Controls["status"].ForeColor=[Drawing.Color]::Tomato }
            'connexion|action requise|Pause' { $item.Row.Controls["status"].ForeColor=[Drawing.Color]::MediumPurple }
            default { $item.Row.Controls["status"].ForeColor=[Drawing.Color]::Silver }
        }
    }
}
function Save-Queue {
    $ids=@()
    foreach($c in $queuePanel.Controls) {
        if($c.Tag -and $c.Tag.App) { $ids += $c.Tag.App.id }
    }
    $ids | ConvertTo-Json | Set-Content -LiteralPath $orderPath -Encoding UTF8
}
function Move-Row($item,$delta) {
    $idx=$script:items.IndexOf($item); $new=$idx+$delta
    if($new -lt 0 -or $new -ge $script:items.Count){return}
    $script:items.RemoveAt($idx); $script:items.Insert($new,$item)
    Render-Queue
}
function Start-Item($item) {
    if($item.Status -eq "Terminé"){return}
    if($item.App.method -eq "manual") {
        Set-ItemStatus $item "En attente d'une action requise"
        Start-Process $item.App.url
        [Windows.Forms.MessageBox]::Show("La page officielle de $($item.App.name) vient de s'ouvrir.`nEffectue l'installation ou la connexion toi-même, puis clique sur « Marquer terminé » dans la ligne correspondante.","Action requise","OK","Information") | Out-Null
        return
    }
    if(-not (Get-Command winget.exe -ErrorAction SilentlyContinue)) {
        Set-ItemStatus $item "Erreur : WinGet introuvable"
        [Windows.Forms.MessageBox]::Show("WinGet est introuvable. Mets à jour « App Installer » depuis le Microsoft Store, puis relance Super Installeur.","WinGet manquant","OK","Warning") | Out-Null
        return
    }
    $active=@($script:items | Where-Object { $_.Process -and -not $_.Process.HasExited }).Count
    if($active -ge $script:parallelLimit) {
        [Windows.Forms.MessageBox]::Show("La limite actuelle est de $script:parallelLimit installation(s) simultanée(s). Termine ou arrête une tâche, ou active le mode parallèle.","File d'attente") | Out-Null
        return
    }
    try {
        $args=@("install","--id",$item.App.packageId,"-e","--accept-source-agreements","--accept-package-agreements","--silent")
        $p=Start-Process -FilePath "winget.exe" -ArgumentList $args -PassThru -WindowStyle Hidden
        $item.Process=$p; $item.Started=$true
        Set-ItemStatus $item "Téléchargement / installation en cours"
    } catch {
        Set-ItemStatus $item "Erreur : démarrage impossible"
    }
}
function Stop-Item($item) {
    if($item.Process -and -not $item.Process.HasExited) {
        try { & taskkill.exe /PID $item.Process.Id /T /F | Out-Null } catch {}
    }
    $item.Process=$null
    Set-ItemStatus $item "Arrêté / annulé"
}
function Render-Queue {
    $queuePanel.SuspendLayout(); $queuePanel.Controls.Clear()
    foreach($item in $script:items) {
        $row=New-Object Windows.Forms.Panel
        $row.Width=960; $row.Height=64; $row.Margin=New-Object Windows.Forms.Padding(2,3,2,3)
        $row.BackColor=$panel; $row.Tag=$item; $item.Row=$row
        $name=New-Object Windows.Forms.Label
        $name.Text=$item.App.name; $name.Font=New-Object Drawing.Font("Segoe UI",10,[Drawing.FontStyle]::Bold)
        $name.Location=New-Object Drawing.Point(12,7); $name.Size=New-Object Drawing.Size(245,22); $name.ForeColor=[Drawing.Color]::White
        $row.Controls.Add($name)
        $status=New-Object Windows.Forms.Label
        $status.Name="status"; $status.Text=$item.Status; $status.Location=New-Object Drawing.Point(12,34)
        $status.Size=New-Object Drawing.Size(300,20); $status.ForeColor=[Drawing.Color]::Silver
        $row.Controls.Add($status)
        $capturedItem=$item
        $up=New-UiButton "↑" 34; $up.Location=New-Object Drawing.Point(585,15)
        $up.Add_Click({ Move-Row $capturedItem -1 }.GetNewClosure()); $row.Controls.Add($up)
        $down=New-UiButton "↓" 34; $down.Location=New-Object Drawing.Point(623,15)
        $down.Add_Click({ Move-Row $capturedItem 1 }.GetNewClosure()); $row.Controls.Add($down)
        $play=New-UiButton "▶ Play" 76; $play.Location=New-Object Drawing.Point(666,15)
        $play.Add_Click({ Start-Item $capturedItem }.GetNewClosure()); $row.Controls.Add($play)
        $pause=New-UiButton "Ⅱ Pause" 76; $pause.Location=New-Object Drawing.Point(746,15)
        $pause.Add_Click({
            if($capturedItem.Process -and -not $capturedItem.Process.HasExited) {
                Stop-Item $capturedItem
                Set-ItemStatus $capturedItem "Pause non prise en charge - relance possible"
            } else { Set-ItemStatus $capturedItem "En attente d'une action requise" }
        }.GetNewClosure()); $row.Controls.Add($pause)
        $stop=New-UiButton "■ Stop" 68; $stop.Location=New-Object Drawing.Point(826,15)
        $stop.Add_Click({ Stop-Item $capturedItem }.GetNewClosure()); $row.Controls.Add($stop)
        $done=New-UiButton "Terminé" 75; $done.Location=New-Object Drawing.Point(898,15)
        $done.Add_Click({
            if($capturedItem.Process -and -not $capturedItem.Process.HasExited){Stop-Item $capturedItem}
            Set-ItemStatus $capturedItem "Terminé"
        }.GetNewClosure()); $row.Controls.Add($done)
        $queuePanel.Controls.Add($row)
    }
    $queuePanel.ResumeLayout()
}
$parallel=New-UiButton "Lancer en parallèle (2)" 175
$parallel.Add_Click({$script:parallelLimit=2; $hint.Text="Mode parallèle activé : jusqu'à 2 installations simultanées."})
$topActions.Controls.Add($parallel)
$serial=New-UiButton "Mode séquentiel (1)" 155
$serial.Add_Click({$script:parallelLimit=1; $hint.Text="Mode séquentiel activé : une installation à la fois."})
$topActions.Controls.Add($serial)
$startNext=New-UiButton "Lancer la prochaine" 145
$startNext.Add_Click({
    $next=$script:items | Where-Object { $_.Status -eq "En attente" } | Select-Object -First 1
    if($next){Start-Item $next}
})
$topActions.Controls.Add($startNext)
$save=New-UiButton "Sauvegarder l'ordre" 150
$save.Add_Click({Save-Queue; [Windows.Forms.MessageBox]::Show("Ordre sauvegardé dans config\order.json.","Super Installeur") | Out-Null})
$topActions.Controls.Add($save)

$timer=New-Object Windows.Forms.Timer
$timer.Interval=1000
$timer.Add_Tick({
    foreach($it in $script:items) {
        if($it.Process) {
            try {
                if($it.Process.HasExited) {
                    $code=$it.Process.ExitCode
                    $it.Process=$null
                    if($code -eq 0){Set-ItemStatus $it "Terminé"}
                    else {Set-ItemStatus $it "Erreur : code $code"}
                }
            } catch {}
        }
    }
})
$timer.Start()
Render-Queue
$form.Add_FormClosing({$timer.Stop(); Save-Queue})
[void]$form.ShowDialog()
