# Orchestrateur : appelle uniquement les fonctions
# .\Main.ps1             -> execution reelle
# .\Main.ps1 -Simulation -> mode -WhatIf
[CmdletBinding()]
param([switch]$Simulation)

# Chargement des fonctions
foreach ($f in Get-ChildItem "$PSScriptRoot\Functions" -Filter *.ps1) { . $f.FullName }

$cimSession = $null
$codeSortie = 0

try {
    # Mission 1
    $config     = Get-AgenceConfig -Path "$PSScriptRoot\config.json" -BasePath $PSScriptRoot
    $cred       = Get-AgenceCredential -CredentialFile $config.CredentialFile
    $cimSession = Test-AgenceConnexion -Server $config.DomainControllerIP -Credential $cred

    # Mission 2
    New-AgenceUsers -CsvPath $config.CsvEmployes -DomainDN $config.DomainDN `
        -DomainName $config.DomainName -Server $config.DomainControllerIP `
        -Credential $cred -WhatIf:$Simulation
    Add-AgenceDnsRecords -CsvPath $config.CsvServeurs -ZoneName $config.DomainName `
        -CimSession $cimSession -WhatIf:$Simulation

    # Mission 3
    Invoke-AgenceAudit -Config $config -Credential $cred | Format-Table -AutoSize
}
catch {
    Write-Host "ERREUR : $($_.Exception.Message)" -ForegroundColor Red
    $codeSortie = 1
}
finally {
    if ($cimSession) { Remove-CimSession -CimSession $cimSession }
}
exit $codeSortie