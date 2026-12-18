#requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][guid]$EnvironmentSubscriptionId,
    [Parameter(Mandatory)][string]$NetworkSubscription,
    [Parameter(Mandatory)][string]$NetworkResourceGroup,
    [Parameter(Mandatory)][string]$NetworkVnetName,
    [Parameter(Mandatory)][string]$EndpointSubnetName,
    [ValidateSet('true', 'false')][string]$AllowSameSubscription = 'false'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if ($EnvironmentSubscriptionId -eq [guid]::Empty) { throw 'Set the workload subscription ID before deployment.' }
$networkId = az account show --subscription $NetworkSubscription --query id -o tsv
if ($LASTEXITCODE -ne 0 -or -not $networkId) { throw "Cannot access networking subscription '$NetworkSubscription' using the environment deployment identity." }
if ([guid]$networkId -eq $EnvironmentSubscriptionId -and $AllowSameSubscription -ne 'true') {
    throw 'The workload and network target the same subscription. Select a separate networking subscription, or explicitly enable the single-subscription demo exception.'
}
$subnet = az network vnet subnet show --subscription $networkId -g $NetworkResourceGroup --vnet-name $NetworkVnetName -n $EndpointSubnetName --query id -o tsv
if ($LASTEXITCODE -ne 0 -or -not $subnet) { throw "Cannot read endpoint subnet '$NetworkVnetName/$EndpointSubnetName' in '$networkId/$NetworkResourceGroup'." }
$storageSuffix = az cloud show --query suffixes.storageEndpoint -o tsv
if ($LASTEXITCODE -ne 0 -or -not $storageSuffix) { throw 'Cannot determine the Azure cloud storage DNS suffix.' }
foreach ($zone in @("privatelink.blob.$storageSuffix", "privatelink.dfs.$storageSuffix", 'privatelink.dev.azuresynapse.net', 'privatelink.sql.azuresynapse.net')) {
    $id = az network private-dns zone show --subscription $networkId -g $NetworkResourceGroup -n $zone --query id -o tsv
    if ($LASTEXITCODE -ne 0 -or -not $id) { throw "Cannot read private DNS zone '$zone' in '$networkId/$NetworkResourceGroup'." }
}
Write-Host "Verified workload subscription '$EnvironmentSubscriptionId', network subnet '$subnet' and all four existing private DNS zones."
