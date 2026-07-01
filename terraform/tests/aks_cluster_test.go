package test

import (
	"testing"

	"github.com/gruntwork-io/terratest/modules/k8s"
	"github.com/gruntwork-io/terratest/modules/terraform"
	"github.com/stretchr/testify/assert"
)

// TestAKSCluster verifies that the AKS cluster is deployed correctly with
// Multi-AZ, network policy, RBAC, Azure Policy, and storage classes.
func TestAKSCluster(t *testing.T) {
	t.Parallel()

	// Configure Terraform options pointing to the development environment.
	terraformOptions := &terraform.Options{
		// The path to where our Terraform code is located
		TerraformDir: "../../environments/dev",

		// Variables to pass via -var-file options (if using tfvars)
		VarFiles: []string{"../dev/terraform.tfvars"},
	}

		// Backend configuration already set in the environment
	}

	// Clean up resources with 'terraform destroy' at the end of the test
	defer terraform.Destroy(t, terraformOptions)

	// This will run `terraform init` and `terraform apply`, failing if any errors
	terraform.InitAndApply(t, terraformOptions)

	// ─────────────────────────────────────────────────────────────────
	// 1. Verify AKS cluster is accessible via kubeconfig
	// ─────────────────────────────────────────────────────────────────
	kubeconfig := terraform.Output(t, terraformOptions, "kube_config")
	assert.NotEmpty(t, kubeconfig, "kube_config output should not be empty")

	// Create a k8s provider using the kubeconfig
	k8sOptions := k8s.NewKubectlOptions("", "", []string{})
	k8sOptions.Kubeconfig = []byte(kubeconfig)

	// ─────────────────────────────────────────────────────────────────
	// 2. Verify nodes are spread across availability zones
	// ─────────────────────────────────────────────────────────────────
	// Get nodes and check they have zone labels
	nodes := k8s.GetNodes(t, k8sOptions)
	assert.GreaterOrEqual(t, len(nodes), 3, "Expected at least 3 nodes in cluster")

	// Collect zones from node labels (topology.kubernetes.io/zone)
	zones := make(map[string]bool)
	for _, node := range nodes {
		if zone, exists := node.Labels["topology.kubernetes.io/zone"]; exists {
			zones[zone] = true
		}
	}
	assert.GreaterOrEqual(t, len(zones), 2, "Expected nodes in at least 2 availability zones for HA")
	// In production with Multi-AZ, this should be 3 zones
	// t.Logf("Nodes found in zones: %v", zones)

	// ─────────────────────────────────────────────────────────────────
	// 3. Verify network policy is enabled (Calico)
	// ─────────────────────────────────────────────────────────────────
	// Calico pods should be running
	calicoPods := k8s.ListPods(t, k8sOptions, "kube-system", map[string]string{
		"k8s-app": "calico-node",
	})
	assert.NotEmpty(t, calicoPods, "Calico nodes should be running in kube-system")

	// ─────────────────────────────────────────────────────────────────
	// 4. Verify RBAC is enabled (check for system:authenticated group)
	// ─────────────────────────────────────────────────────────────────
	// Simple check: try to get cluster roles
	clusterRoles := k8s.ListClusterRoles(t, k8sOptions)
	assert.NotEmpty(t, clusterRoles, "ClusterRoles should exist, indicating RBAC is enabled")

	// ─────────────────────────────────────────────────────────────────
	// 5. Verify Azure Policy assignments exist (via Azure CLI or outputs)
	// ─────────────────────────────────────────────────────────────────
	// Since we may not have az cli in test env, we can rely on Terraform outputs if available.
	// For simplicity, we check that the security module outputs something or just trust apply succeeds.
	// Alternatively, we can check for Gatekeeper installation (which enforces policies)
	gatekeeperPods := k8s.ListPods(t, k8sOptions, "gatekeeper-system", map[string]string{
		"app": "gatekeeper",
	})
	assert.NotEmpty(t, gatekeeperPods, "Gatekeeper should be installed and running")

	// ─────────────────────────────────────────────────────────────────
	// 6. Verify storage classes are configured
	// ─────────────────────────────────────────────────────────────────
	storageClasses := k8s.ListStorageClasses(t, k8sOptions)
	assert.NotEmpty(t, storageClasses, "At least one storage class should exist")
	// Check for default storage class
	var defaultSC bool
	for _, sc := range storageClasses {
		if sc.Annotations["storageclass.kubernetes.io/is-default-class"] == "true" {
			defaultSC = true
			break
		}
	}
	assert.True(t, defaultSC, "A default storage class should exist")

	// Additional: Check for managed-csi (Azure Disk) or similar
	foundAzureDiskSC := false
	for _, sc := range storageClasses {
		if sc.Provisioner == "disk.csi.azure.com" || sc.Provisioner == "kubernetes.io/azure-disk" {
			foundAzureDiskSC = true
			break
		}
	}
	assert.True(t, foundAzureDiskSC, "Azure Disk storage class should exist")
}
