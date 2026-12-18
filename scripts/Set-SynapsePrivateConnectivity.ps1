#requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$NetworkSubscription,
    [Parameter(Mandatory)][string]$NetworkResourceGroup,
    [Parameter(Mandatory)][string]$NetworkVnetName,
    [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$EndpointSubnetName,
    [Parameter(Mandatory)][string]$EnvironmentSubscriptionId,
    [Parameter(Mandatory)][string]$EnvironmentResourceGroup,
    [Parameter(Mandatory)][ValidateSet('dev', 'test', 'prod')][string]$EnvironmentName,
    [Parameter(Mandatory)][string]$WorkspaceName,
    [string]$TemplateFile = (Join-Path $PSScriptRoot '..\infra\runner\connectivity.bicep')
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$json = az synapse workspace show --subscription $EnvironmentSubscriptionId --resource-group $EnvironmentResourceGroup --name $WorkspaceName --output json
if ($LASTEXITCODE -ne 0) { throw "Cannot resolve workspace '$WorkspaceName' for private connectivity." }
$workspace = $json | ConvertFrom-Json
if (-not $workspace.defaultDataLakeStorage.resourceId) { throw 'Workspace default data lake resource ID is missing.' }

$location = az network vnet show --subscription $NetworkSubscription --resource-group $NetworkResourceGroup --name $NetworkVnetName --query location --output tsv
if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($location)) {
    throw "Cannot resolve the location of VNet '$NetworkVnetName' in '$NetworkSubscription/$NetworkResourceGroup'."
}
$parameters = @{
    environmentName = @{ value = $EnvironmentName }
    storageAccountId = @{ value = $workspace.defaultDataLakeStorage.resourceId }
    synapseWorkspaceId = @{ value = $workspace.id }
    networkVnetName = @{ value = $NetworkVnetName }
    location = @{ value = $location }
    endpointSubnetName = @{ value = $EndpointSubnetName }
}
$parameterFile = Join-Path ([IO.Path]::GetTempPath()) "$([guid]::NewGuid()).parameters.json"
try {
    @{ '$schema' = 'https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#'; contentVersion = '1.0.0.0'; parameters = $parameters } |
        ConvertTo-Json -Depth 12 | Set-Content -LiteralPath $parameterFile -Encoding utf8
    az deployment group create --subscription $NetworkSubscription --resource-group $NetworkResourceGroup --name "connectivity-$EnvironmentName" `
        --template-file $TemplateFile --parameters "@$parameterFile" --output none
    if ($LASTEXITCODE -ne 0) { throw "Private connectivity deployment failed for '$EnvironmentName'." }
} finally {
    if (Test-Path -LiteralPath $parameterFile) { Remove-Item -LiteralPath $parameterFile -Force }
}
