# Pre-Deploy Checklist

Complete these items before the first pipeline run. Details are in
[customer-prerequisites.md](./customer-prerequisites.md) and
[deployment-runbook.md](./deployment-runbook.md).

## 1. Repository values

- [ ] Set real `subscriptionId.dev`, `.test` and `.prod` in
      `azure-pipelines/templates/variables.yml` (shipped as all-zero placeholders).
- [ ] Confirm `runnerResourceGroup`, `resourceGroup.*`, `runnerLocation` and the VNet CIDRs fit your network.
- [ ] In `azure-pipelines/templates/variables.yml`, set `networkSubscription` to the networking
      subscription GUID, `networkResourceGroup` to the group containing the VNet and DNS zones,
      `networkVnetName` to the existing VNet, and `networkEndpointSubnet` to the existing subnet
      name. Leave `allowSameSubscriptionNetwork: 'false'` for the customer. Workload IDs above
      must not point at the networking subscription.
- [ ] Set `deployPipelineId` and `synapseArtifactPipelineId` to the numeric IDs of the pipelines created in step 3.
- [ ] Decide the region per environment. Runner and dev use `westus3`; test and prod use `eastus2`.
- [ ] If prod diagnostics are enabled, replace the example `logAnalyticsWorkspaceId` with a real workspace ID.
- [ ] Review `publicNetworkAccess`. It is `Enabled` in all environments, which suits a PoC only.

## 2. Azure

- [ ] Subscription(s) and resource groups exist, including the shared runner resource group.
- [ ] Each environment identity has workload deployment permissions and scoped endpoint deployment,
      VNet read, DNS and subnet access in the networking subscription. Supply the existing endpoint subnet
      and verify DNS and routing from the runner per the [networking procedure](deployment-runbook.md#shared-networking-subscription-both-ci-platforms).
- [ ] Azure resource providers are registered (Synapse, Storage, Key Vault, Network, Compute).
- [ ] The Synapse service principal has a Synapse role (Administrator or Artifact Publisher) in Synapse Studio.

## 3. Azure DevOps

- [ ] Azure Resource Manager service connections (workload identity federation):
      `sc-synapse-runner-wif`, `sc-synapse-dev-wif`, `sc-synapse-test-wif`, `sc-synapse-prod-wif`.
- [ ] Agent pool `synapse-private` exists.
- [ ] Environments `runner`, `dev`, `test` and `prod` exist, with approvals on test and prod.
- [ ] Pipelines created from `azure-pipelines/deploy.yml` and `azure-pipelines/publish-artifacts.yml`
      (and `rollback-artifacts.yml` if needed). Permit the service connections, pool and environments on first run.
- [ ] Set secret `runnerAdminPassword` on bootstrap and infrastructure deployment. On infrastructure
      deployment and rollback set secret `sqlAdministratorPassword.<environment>` for each target.
      The YAML maps it to `SYNAPSE_SQL_ADMIN_PASSWORD`; do not use the offline validation placeholder.

## 4. First run

- [ ] Confirm endpoint ownership with the network team. Infrastructure deployment creates or updates
      endpoints and DNS zone groups; there is no verify-only mode. Do not run it against
      network-team-owned endpoints without approval. For an existing environment with the required
      deployment outputs and publishing permissions, verify all five endpoint targets/approvals and
      runner connectivity, then use artifact publication only.
- [ ] If the runner VNet is new, run `deploy-runner.yml` first so the network team can configure
      peering/routing and private DNS resolution from that VNet before workload deployment.
- [ ] Run `deploy.yml` with `deploymentTarget = dev`. Confirm Bootstrap, Package and Deploy - dev succeed.
      Check the deployment log shows the intended **different subscription IDs**, the five approved
      private endpoints are in the network RG, and the runner's private DNS/TCP check passes.
- [ ] Run `publish-artifacts.yml` with `deploymentTarget = dev`.
- [ ] In Synapse Studio, confirm `PL_CopyRawToCurated` appears under Integrate.
- [ ] Publication uploads the sample file. Run the published copy pipeline, wait for **Succeeded**
      in Synapse Monitor, and verify its output in the curated filesystem. An accepted run ID is not a successful copy.
